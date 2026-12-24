import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.ScriptPack;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.ABCException;
import com.jpexs.decompiler.flash.abc.types.ClassInfo;
import com.jpexs.decompiler.flash.abc.types.InstanceInfo;
import com.jpexs.decompiler.flash.abc.types.Multiname;
import com.jpexs.decompiler.flash.abc.types.Namespace;
import com.jpexs.decompiler.flash.abc.types.traits.Trait;
import com.jpexs.decompiler.flash.abc.types.traits.TraitClass;
import com.jpexs.decompiler.flash.abc.types.traits.TraitMethodGetterSetter;
import com.jpexs.decompiler.flash.abc.types.MethodBody;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

/**
 * Per-frame cutscene reporting for the TAS bridge.
 *
 * Splices a small guarded block at the start of Main.enterFrameTick:
 *   if (ExternalInterface.available)
 *       ExternalInterface.call("addFrame", !this.speedChangeAllowed);
 * FFDec insertInstruction adjusts existing jump offsets, so the rest of
 * enterFrameTick is untouched (unlike the full-method rebuild in
 * PatchBridgeEnterFrame, which drops exceptions).
 *
 * NOTE: a try/catch version of this block failed AVM2 verification on every
 * frame with "Error #1031: Scope depth is unbalanced. 0 != 1" (the exception
 * handler's scope depth disagrees with the fall-through path), freezing the
 * game in the boot logo. Do not reintroduce the handler; the available-guard
 * plus Ruffle's non-throwing EI.call for missing JS functions is sufficient.
 *
 * v3 adds, after the addFrame call: if JS returned armed (1) and a cutscene
 * is active (!speedChangeAllowed), dispatch Input.esc.signalCommandDown
 * synchronously in this tick (before guiTick dispatch later in
 * enterFrameTick). Cutscene.endCutscene then runs this tick and, with
 * transitions off, destroy() removes the cutscene this tick - a 1-frame
 * skip, which no JS-side dispatch can achieve (JS runs either inside this
 * splice via the EI call, or between ticks after the input pump missed).
 * The dispatch repeats every frame while a cutscene is active; after the
 * first dispatch endCutscene has removed its addOnce listener, so later
 * dispatches are no-ops. Gating: JS addFrame returns true only when both
 * auto-skip and predictive-skip checkboxes are on (older JS returns
 * undefined -> convert_i 0 -> dispatch gated off, backward compatible).
 *
 * v4/v5 adds a second per-frame call, ExternalInterface.call("addFast"):
 * when JS returns truthy, the splice applies the fast settings directly on
 * ProfileState.instance using the game's own "Potato" quality preset values
 * (optionResolution "50%", optionQuality "low", optionAntialiasing "Off",
 * optionSmoke "Off", optionFallingObjects "Off", optionClouds "Off") plus
 * the fast UI options (optionShopAnimation "Off", optionEnableShopAnim
 * false, optionEnableTransition false, optionConfirmSaveDeletion false) and
 * calls Main.applyRenderQuality(). This replaces reliance on the 1 Hz
 * heartbeat command queue for fast settings (which could take seconds to
 * drain, was queued twice per request, and never applied the quality part
 * because applyRenderQuality is only called on Desktop from optionQuality
 * and was not invoked at all). Being idempotent per frame, the settings are
 * guaranteed applied from the first frame the JS asks for them, including
 * after an SWF reload. Old JS without window.addFast -> call returns
 * undefined -> 0 -> no-op; old SWF never calls addFast.
 *
 * NOTE on the cutscene dispatch above: JS window.addFrame returns true only
 * on the tick that first observes a cutscene (edge-triggered), so the splice
 * dispatches Input.esc exactly once per cutscene. It used to return true on
 * every armed tick; once Cutscene's addOnce listener was consumed, the extra
 * dispatches reached ShopEngine/GameEngine escPressed -> Main.showOptionsMenu
 * and the game landed in the options menu after the intro skip.
 *
 * JS (window.addFrame) counts SWF frames and can dispatch a cutscene-skip
 * Escape synchronously inside the very tick that first observes the cutscene
 * - enabling verified first-available-frame skips instead of the 1s-heartbeat
 * detection latency.
 *
 * v8 adds window.addTickGate() at the top of enterFrameTick: Ruffle calls
 * enterFrameTick 2-5 times per rendered frame (ENTER_FRAME+RENDER plus
 * duplicate ENTER_FRAME listeners added by Main.resumeGame). JS returns 1 for
 * the duplicate invocations inside the same JS task and the splice returns
 * immediately, so fixed-delta simulation advances exactly one step per
 * painted frame instead of 2-5 variable steps.
 *
 * Usage: PatchFrameBridge <in.swf> <out.swf>
 */
public class PatchFrameBridge {
    static String traitName(ABC abc, Trait t) {
        try {
            Multiname m = abc.constants.getMultiname(t.name_index);
            int si = m.name_index;
            if (si <= 0 || si >= abc.constants.getStringCount()) return "";
            return abc.constants.getString(si);
        } catch (Exception e) { return ""; }
    }

    static String nsName(ABC abc, Multiname m) {
        try {
            if (m.namespace_index > 0) {
                Namespace ns = abc.constants.getNamespace(m.namespace_index);
                if (ns.name_index > 0) return abc.constants.getString(ns.name_index);
            }
        } catch (Exception e) {}
        return "";
    }

    // Find a multiname by simple name, preferring a namespace; prints all candidates.
    static int findMn(ABC abc, String name, String preferredNs) {
        int first = -1;
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) {
            Multiname m = abc.constants.getMultiname(i);
            if (m == null) continue;
            try {
                int si = m.name_index;
                String n = (si > 0 && si < abc.constants.getStringCount()) ? abc.constants.getString(si) : "";
                if (!name.equals(n)) continue;
                String nsn = "";
                if (m.namespace_index > 0) {
                    Namespace nsObj = abc.constants.getNamespace(m.namespace_index);
                    if (nsObj != null && nsObj.name_index > 0) nsn = abc.constants.getString(nsObj.name_index);
                }
                System.out.println("  candidate " + name + " idx=" + i + " ns=[" + nsn + "] kind=" + m.kind);
                if (first < 0) first = i;
                if (preferredNs.equals(nsn)) return i;
            } catch (Exception e) {}
        }
        return first;
    }

    static int findQName(ABC abc, String ns, String name) {
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) {
            Multiname m = abc.constants.getMultiname(i);
            if (m == null) continue;
            if (m.kind != Multiname.QNAME && m.kind != Multiname.QNAMEA) continue;
            try {
                int si = m.name_index;
                String n = (si > 0 && si < abc.constants.getStringCount()) ? abc.constants.getString(si) : "";
                if (!name.equals(n)) continue;
                if (ns.equals(nsName(abc, m))) return i;
            } catch (Exception e) {}
        }
        return -1;
    }

    // Add a public QName in a package namespace (matches AS3 public method traits
    // that FFDec's -importScript adds to MainMenu later in the build).
    static int addQName(ABC abc, String name, int nsKind, String nsName) {
        int nsStr = abc.constants.addString(nsName);
        int nsIdx = abc.constants.addNamespace(nsKind, nsStr);
        Multiname m = new Multiname();
        m.kind = Multiname.QNAME;
        m.name_index = abc.constants.addString(name);
        m.namespace_index = nsIdx;
        m.qname_index = 0;
        return abc.constants.addMultiname(m);
    }

    // Emit: ProfileState.instance.<prop> = <string|false>
    static void addFastSet(List<AVM2Instruction> bl, int psClassMn, int instMn, boolean isString, int strIdx, int propMn) {
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{psClassMn}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{instMn}));
        if (isString) bl.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{strIdx}));
        else bl.add(new AVM2Instruction(0, AVM2Instructions.PushFalse, new int[]{}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{propMn}));
    }

    public static void main(String[] args) throws Exception {
        if (args.length < 2) {
            System.err.println("Usage: PatchFrameBridge <in.swf> <out.swf>");
            System.exit(2);
        }
        String inPath = args[0];
        String outPath = args[1];
        SWF swf;
        try (FileInputStream fis = new FileInputStream(inPath)) { swf = new SWF(fis, false); }
        ABC abc = swf.getAbcList().get(0).getABC();

        int eiMn = findQName(abc, "flash.external", "ExternalInterface");
        int callMn = findQName(abc, "", "call");
        int availMn = findQName(abc, "", "available");
        int speedMn = findQName(abc, "src:Main", "speedChangeAllowed"); // Main.speedChangeAllowed getter
        if (speedMn < 0) speedMn = findMn(abc, "speedChangeAllowed", "src:Main");
        if (speedMn < 0) throw new RuntimeException("Main.speedChangeAllowed multiname not found");
        int addFrameStr = abc.constants.addString("addFrame");
        int addFastStr = abc.constants.addString("addFast");
        int addSpeedStr = abc.constants.addString("addSpeed");
        int addTickGateStr = abc.constants.addString("addTickGate");
        int inputMn = findQName(abc, "src.system", "Input");
        int escMn = findMn(abc, "esc", "src.system");
        int sigDownMn = findMn(abc, "signalCommandDown", "");
        if (sigDownMn < 0) sigDownMn = findMn(abc, "signalCommandDown", "lbg.inputmanager.inputcommands");
        int dispatchMn = findMn(abc, "dispatch", "");
        if (dispatchMn < 0) dispatchMn = findMn(abc, "dispatch", "org.osflash.signals");
        // Fast-settings application (v4): per-frame addFast() -> set the stock
        // options on ProfileState.instance and apply them immediately.
        int profileStateMn = findQName(abc, "src.system", "ProfileState");
        int mainClassMn = findQName(abc, "src", "Main");
        int instanceMn = findMn(abc, "instance", "");
        int mQuality = findMn(abc, "optionQuality", "");
        int mShopAnim = findMn(abc, "optionShopAnimation", "");
        int mEnableShopAnim = findMn(abc, "optionEnableShopAnim", "");
        int mEnableTransition = findMn(abc, "optionEnableTransition", "");
        int mConfirmSaveDeletion = findMn(abc, "optionConfirmSaveDeletion", "");
        int mAntialiasing = findMn(abc, "optionAntialiasing", "");
        int mSmoke = findMn(abc, "optionSmoke", "");
        int mFallingObjects = findMn(abc, "optionFallingObjects", "");
        int mClouds = findMn(abc, "optionClouds", "");
        int mResolution = findMn(abc, "optionResolution", "");
        int applyRqMn = findMn(abc, "applyRenderQuality", "");
        // Native Steam Ruffle bridge hooks: call MainMenu.tasNativeFrameTick(...)
        // from enterFrameTick and MainMenu.tasNativeFixedDelta() from
        // DeltaTimer.tickTimer. Both are no-ops in the browser build (native
        // mode is enabled only when the SWF is launched with -Pnative=1).
        int mainMenuClsMn = findQName(abc, "src.gui", "MainMenu");
        if (mainMenuClsMn < 0) throw new RuntimeException("MainMenu class multiname not found");
        // Public static methods in FFDec-compiled package classes use the
        // unnamed public namespace, not the package namespace (verified with
        // DumpNs: tasShopCommand has ns=[] kind=22 QName).
        int nativeFrameMn = addQName(abc, "tasNativeFrameTick", Namespace.KIND_PACKAGE, "");
        int nativeFixedMn = addQName(abc, "tasNativeFixedDelta", Namespace.KIND_PACKAGE, "");
        // Accurate shop input driver per-accepted-frame hook (browser path; the
        // native path calls the same method from tasNativeFrameTick because
        // ExternalInterface is unavailable in native Ruffle).
        int shopFrameMn = addQName(abc, "tasShopInputFrameTick", Namespace.KIND_PACKAGE, "");
        // "Potato" quality preset values from the game's own OptionsMenu.QUALITY_PRESETS:
        // resolution "50%", antialiasing "Off", quality "low", effects "Off", clouds "Off".
        int strLow = abc.constants.addString("low");
        int strOff = abc.constants.addString("Off");
        int str50 = abc.constants.addString("50%");
        System.out.println("EI=" + eiMn + " call=" + callMn + " available=" + availMn + " speedChangeAllowed=" + speedMn + " addFrameStr=" + addFrameStr + " addFastStr=" + addFastStr + " addSpeedStr=" + addSpeedStr);
        System.out.println("Input=" + inputMn + " esc=" + escMn + " signalCommandDown=" + sigDownMn + " dispatch=" + dispatchMn);
        System.out.println("FastSettings(Potato): ProfileState=" + profileStateMn + " Main=" + mainClassMn + " instance=" + instanceMn
            + " optionQuality=" + mQuality + " optionShopAnimation=" + mShopAnim + " optionEnableShopAnim=" + mEnableShopAnim
            + " optionEnableTransition=" + mEnableTransition + " optionConfirmSaveDeletion=" + mConfirmSaveDeletion
            + " optionAntialiasing=" + mAntialiasing + " optionSmoke=" + mSmoke + " optionFallingObjects=" + mFallingObjects
            + " optionClouds=" + mClouds + " optionResolution=" + mResolution
            + " applyRenderQuality=" + applyRqMn + " low=" + strLow + " Off=" + strOff + " 50%=" + str50);
        if (eiMn < 0 || callMn < 0 || availMn < 0) throw new RuntimeException("missing multinames (ei/call/available)");
        if (inputMn < 0 || escMn < 0 || sigDownMn < 0 || dispatchMn < 0) throw new RuntimeException("missing multinames (input/esc/signal/dispatch)");
        if (profileStateMn < 0 || mainClassMn < 0 || instanceMn < 0 || mQuality < 0 || mShopAnim < 0 || mEnableShopAnim < 0 || mEnableTransition < 0 || mConfirmSaveDeletion < 0 || mAntialiasing < 0 || mSmoke < 0 || mFallingObjects < 0 || mClouds < 0 || mResolution < 0 || applyRqMn < 0)
            throw new RuntimeException("missing fast-settings multinames");

        TraitClass main = null;
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))) {
            Trait t = sp.getPublicTrait();
            if (t instanceof TraitClass) { main = (TraitClass) t; break; }
        }
        if (main == null) throw new RuntimeException("Main not found");
        InstanceInfo ii = abc.instance_info.get(main.class_info);

        MethodBody body = null;
        for (Trait tr : ii.instance_traits.traits) {
            if (!"enterFrameTick".equals(traitName(abc, tr))) continue;
            if (tr instanceof TraitMethodGetterSetter) {
                body = abc.findBody(((TraitMethodGetterSetter) tr).method_info);
                System.out.println("Found enterFrameTick method_info=" + ((TraitMethodGetterSetter) tr).method_info);
            }
        }
        if (body == null) throw new RuntimeException("enterFrameTick body not found");

        // Main speed fields (found via instance trait multinames so we set the
        // same private fields the game's toggleTurbo/toggleSloMo use).
        int mDeltaTurbo = -1, mSuspendedTurbo = -1;
        for (Trait tr : ii.instance_traits.traits) {
            String tn = traitName(abc, tr);
            if ("_deltaTurboMult".equals(tn)) mDeltaTurbo = tr.name_index;
            if ("_suspendedTurboMult".equals(tn)) mSuspendedTurbo = tr.name_index;
        }
        if (mDeltaTurbo < 0 || mSuspendedTurbo < 0) throw new RuntimeException("Main speed fields not found (delta=" + mDeltaTurbo + " suspended=" + mSuspendedTurbo + ")");
        System.out.println("Speed fields: _deltaTurboMult=" + mDeltaTurbo + " _suspendedTurboMult=" + mSuspendedTurbo);

        AVM2Code code = body.getCode();

        // Already hooked? Look for pushstring "addFrame" in this method.
        for (AVM2Instruction ins : code.code) {
            if (ins.definition.instructionCode == AVM2Instructions.PushString && ins.operands.length >= 1) {
                try {
                    if ("addFrame".equals(abc.constants.getString(ins.operands[0]))) {
                        System.out.println("Already hooked (addFrame pushstring present); leaving unchanged");
                        return;
                    }
                } catch (Exception e) {}
            }
        }

        int insertPos = 0;
        if (code.code.size() >= 2
            && code.code.get(0).definition.instructionCode == AVM2Instructions.GetLocal0
            && code.code.get(1).definition.instructionCode == AVM2Instructions.PushScope) {
            insertPos = 2;
        }
        System.out.println("Inserting frame-bridge block at position " + insertPos + " (code size " + code.code.size() + ")");

        // No try/catch (see class comment: handler breaks scope-depth verify).
        // Guard with EI.available + forward jumps only (no scope changes):
        //   if (ExternalInterface.available) {
        //     if (EI.call("addFrame", !speedChangeAllowed))   // armed skip
        //         if (!speedChangeAllowed)
        //             Input.esc.signalCommandDown.dispatch();
        //     if (EI.call("addFast")) {                        // per-frame fast settings
        //         ps = ProfileState.instance;
        //         ps.optionQuality = "8x8";
        //         ps.optionShopAnimation = "Off";
        //         ps.optionEnableShopAnim = false;
        //         ps.optionEnableTransition = false;
        //         ps.optionConfirmSaveDeletion = false;
        //         ps.optionAntialiasing = "Off";   // web/PlugIn path of applyRenderQuality
        //         Main.applyRenderQuality();
        //     }
        //   }
        // Lend:
        // addFast is a separate JS function (window.addFast) so window.addFrame
        // keeps returning a plain boolean and older SWFs/JS stay compatible.
        ArrayList<AVM2Instruction> bl = new ArrayList<AVM2Instruction>();
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{availMn}));
        int jAvail = bl.size(); bl.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0})); // -> Lend
        // --- per-rendered-frame tick gate (v8) ---
        // Ruffle invokes enterFrameTick several times per rendered frame
        // (ENTER_FRAME + RENDER and duplicate ENTER_FRAME registrations from
        // Main.resumeGame). With fixed delta every call advanced the whole
        // simulation by a full step, so the number of steps per painted frame
        // varied with UI invalidation. JS returns 1 for invocations in the
        // same JS task/frame; return immediately from enterFrameTick for those
        // so each rendered frame ticks the game exactly once.
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{addTickGateStr}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.CallProperty, new int[]{callMn, 1}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.ConvertI, new int[]{}));
        int jGate = bl.size(); bl.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0})); // 0 -> Lbody
        bl.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));
        int lBody = bl.size();
        // --- cutscene skip (v3) ---
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{addFrameStr}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{speedMn}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.Not, new int[]{}));
        // second addFrame arg: actual live game speed multiplier (for JS state/status)
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{mDeltaTurbo}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.CallProperty, new int[]{callMn, 3}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.ConvertI, new int[]{}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.SetLocal2, new int[]{}));
        // Per-accepted-SWF-frame hook for the accurate shop input driver (runs
        // after addFrame updated the JS frame counter, before the game body).
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMenuClsMn}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{shopFrameMn, 0}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{}));
        int jSkip1 = bl.size(); bl.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0})); // -> Lskip
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{speedMn}));
        int jSkip2 = bl.size(); bl.add(new AVM2Instruction(0, AVM2Instructions.IfTrue, new int[]{0})); // -> Lskip
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{inputMn}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{escMn}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{sigDownMn}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{dispatchMn, 0}));
        int lSkip = bl.size();
        // --- fast settings (v4) ---
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{addFastStr}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.CallProperty, new int[]{callMn, 1}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.ConvertI, new int[]{}));
        int jFast = bl.size(); bl.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0})); // -> Lend
        // Potato quality preset (matches game OptionsMenu.QUALITY_PRESETS "Potato"):
        addFastSet(bl, profileStateMn, instanceMn, true, str50, mResolution);       // 50%
        addFastSet(bl, profileStateMn, instanceMn, true, strLow, mQuality);          // low (Desktop path)
        addFastSet(bl, profileStateMn, instanceMn, true, strOff, mAntialiasing);     // Off (web/PlugIn path)
        addFastSet(bl, profileStateMn, instanceMn, true, strOff, mSmoke);            // effects Off
        addFastSet(bl, profileStateMn, instanceMn, true, strOff, mFallingObjects);   // effects Off
        addFastSet(bl, profileStateMn, instanceMn, true, strOff, mClouds);           // clouds Off
        // Fast UI settings:
        addFastSet(bl, profileStateMn, instanceMn, true, strOff, mShopAnim);
        addFastSet(bl, profileStateMn, instanceMn, false, 0, mEnableShopAnim);
        addFastSet(bl, profileStateMn, instanceMn, false, 0, mEnableTransition);
        addFastSet(bl, profileStateMn, instanceMn, false, 0, mConfirmSaveDeletion);
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainClassMn}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{applyRqMn, 0}));
        // --- per-frame speed multiplier request (v6) ---
        // var sp:Number = Number(EI.call("addSpeed")); // JS returns 0 when none pending
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{addSpeedStr}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.CallProperty, new int[]{callMn, 1}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.ConvertD, new int[]{}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.SetLocal2, new int[]{}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{}));
        int jSpeed = bl.size(); bl.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0})); // 0/NaN -> Lend
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{mDeltaTurbo}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1}));
        bl.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{mSuspendedTurbo}));
        int lEnd = bl.size(); // first original instruction

        int bsize = bl.size();
        for (int k = 0; k < bsize; k++) {
            code.insertInstruction(insertPos + k, bl.get(k), body);
        }

        // Fix the forward jumps: lEnd -> first original instruction, lSkip -> in-block.
        int[][] jumps = new int[][]{{jAvail, lEnd}, {jGate, lBody}, {jSkip1, lSkip}, {jSkip2, lSkip}, {jFast, lEnd}, {jSpeed, lEnd}};
        AVM2Instruction afterBlock = code.code.get(insertPos + bsize);
        for (int[] jt : jumps) {
            AVM2Instruction jumpIns = code.code.get(insertPos + jt[0]);
            AVM2Instruction target = jt[1] >= bsize ? afterBlock : code.code.get(insertPos + jt[1]);
            long jumpEnd = jumpIns.getAddress() + jumpIns.getBytesLength();
            jumpIns.operands[0] = (int)(target.getAddress() - jumpEnd);
            System.out.println("jump@" + jt[0] + " -> blockIdx " + jt[1] + " operand=" + jumpIns.operands[0] + " targetAddr=" + target.getAddress());
        }

        if (body.max_stack < 4) body.max_stack = 4;

        // Native Steam Ruffle per-frame hook (inserted BEFORE the EI block so it
        // runs even when ExternalInterface.available is false):
        //   MainMenu.tasNativeFrameTick(!this.speedChangeAllowed, this._deltaTurboMult);
        ArrayList<AVM2Instruction> nb = new ArrayList<AVM2Instruction>();
        nb.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMenuClsMn}));
        nb.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        nb.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{speedMn}));
        nb.add(new AVM2Instruction(0, AVM2Instructions.Not, new int[]{}));
        nb.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        nb.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{mDeltaTurbo}));
        nb.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{nativeFrameMn, 2}));
        for (int k = 0; k < nb.size(); k++) code.insertInstruction(insertPos + k, nb.get(k), body);
        if (body.max_stack < 4) body.max_stack = 4;

        body.setCode(code);
        body.setModified();

        System.out.println("Frame bridge inserted (+native hook). New code size: " + code.code.size());

        // --- fixed-delta request (v7) in DeltaTimer.tickTimer ---
        // if (ExternalInterface.available) {
        //   var fd:Number = Number(EI.call("addFixedDelta"));
        //   if (fd) return fd;
        // }
        // [original tickTimer body]
        // JS returns 0 when fixed delta is unchecked/off, or the requested delta.
        int addFixedStr = abc.constants.addString("addFixedDelta");
        TraitClass deltaClass = null;
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("lbg.compositetick.DeltaTimer"))) {
            Trait t = sp.getPublicTrait();
            if (t instanceof TraitClass) { deltaClass = (TraitClass) t; break; }
        }
        if (deltaClass == null) throw new RuntimeException("DeltaTimer class not found");
        InstanceInfo dii = abc.instance_info.get(deltaClass.class_info);
        MethodBody dtBody = null;
        for (Trait tr : dii.instance_traits.traits) {
            if ("tickTimer".equals(traitName(abc, tr)) && tr instanceof TraitMethodGetterSetter) {
                dtBody = abc.findBody(((TraitMethodGetterSetter) tr).method_info);
            }
        }
        if (dtBody == null) throw new RuntimeException("DeltaTimer.tickTimer body not found");
        AVM2Code dcode = dtBody.getCode();
        int fInsert = 0;
        if (dcode.code.size() >= 2
            && dcode.code.get(0).definition.instructionCode == AVM2Instructions.GetLocal0
            && dcode.code.get(1).definition.instructionCode == AVM2Instructions.PushScope) {
            fInsert = 2;
        }
        ArrayList<AVM2Instruction> fb = new ArrayList<AVM2Instruction>();
        fb.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
        fb.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{availMn}));
        int fj1 = fb.size(); fb.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0}));
        fb.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
        fb.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{addFixedStr}));
        fb.add(new AVM2Instruction(0, AVM2Instructions.CallProperty, new int[]{callMn, 1}));
        fb.add(new AVM2Instruction(0, AVM2Instructions.ConvertD, new int[]{}));
        fb.add(new AVM2Instruction(0, AVM2Instructions.SetLocal1, new int[]{}));
        fb.add(new AVM2Instruction(0, AVM2Instructions.GetLocal1, new int[]{}));
        int fj2 = fb.size(); fb.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0}));
        fb.add(new AVM2Instruction(0, AVM2Instructions.GetLocal1, new int[]{}));
        fb.add(new AVM2Instruction(0, AVM2Instructions.ReturnValue, new int[]{}));
        int fbsize = fb.size();
        for (int k = 0; k < fbsize; k++) dcode.insertInstruction(fInsert + k, fb.get(k), dtBody);
        AVM2Instruction afterFixed = dcode.code.get(fInsert + fbsize);
        for (int ji : new int[]{fj1, fj2}) {
            AVM2Instruction jumpIns = dcode.code.get(fInsert + ji);
            jumpIns.operands[0] = (int)(afterFixed.getAddress() - (jumpIns.getAddress() + jumpIns.getBytesLength()));
        }
        if (dtBody.max_stack < 4) dtBody.max_stack = 4;
        // Native Steam Ruffle fixed-delta hook (inserted BEFORE the EI block):
        //   var nd:Number = MainMenu.tasNativeFixedDelta();
        //   if (nd) return nd;
        ArrayList<AVM2Instruction> nfb = new ArrayList<AVM2Instruction>();
        nfb.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMenuClsMn}));
        nfb.add(new AVM2Instruction(0, AVM2Instructions.CallProperty, new int[]{nativeFixedMn, 0}));
        nfb.add(new AVM2Instruction(0, AVM2Instructions.ConvertD, new int[]{}));
        nfb.add(new AVM2Instruction(0, AVM2Instructions.SetLocal1, new int[]{}));
        nfb.add(new AVM2Instruction(0, AVM2Instructions.GetLocal1, new int[]{}));
        int nfj = nfb.size(); nfb.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0}));
        nfb.add(new AVM2Instruction(0, AVM2Instructions.GetLocal1, new int[]{}));
        nfb.add(new AVM2Instruction(0, AVM2Instructions.ReturnValue, new int[]{}));
        int nfbsize = nfb.size();
        for (int k = 0; k < nfbsize; k++) dcode.insertInstruction(fInsert + k, nfb.get(k), dtBody);
        AVM2Instruction afterNativeFixed = dcode.code.get(fInsert + nfbsize);
        AVM2Instruction njump = dcode.code.get(fInsert + nfj);
        njump.operands[0] = (int)(afterNativeFixed.getAddress() - (njump.getAddress() + njump.getBytesLength()));
        if (dtBody.max_stack < 4) dtBody.max_stack = 4;
        dtBody.setCode(dcode);
        dtBody.setModified();
        System.out.println("DeltaTimer fixed-delta bridge inserted (+native hook). New code size: " + dcode.code.size());

        Object tag = swf.getAbcList().get(0);
        if (tag instanceof com.jpexs.decompiler.flash.tags.DoABC2Tag) ((com.jpexs.decompiler.flash.tags.DoABC2Tag)tag).setModified(true);
        else if (tag instanceof com.jpexs.decompiler.flash.tags.DoABCTag) ((com.jpexs.decompiler.flash.tags.DoABCTag)tag).setModified(true);
        try (FileOutputStream fos = new FileOutputStream(outPath)) { swf.saveTo(fos); }
        System.out.println("Saved: " + outPath + " (" + new File(outPath).length() + " bytes)");
    }
}
