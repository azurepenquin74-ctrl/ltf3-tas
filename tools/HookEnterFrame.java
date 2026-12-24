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

public class HookEnterFrame {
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

    static int findQName(ABC abc, String ns, String name) {
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) {
            Multiname m = abc.constants.getMultiname(i);
            if (m == null) continue;
            if (m.kind != Multiname.QNAME && m.kind != Multiname.QNAMEA) continue;
            try {
                int si = m.name_index;
                String n = (si > 0 && si < abc.constants.getStringCount()) ? abc.constants.getString(si) : "";
                if (!name.equals(n)) continue;
                String nsn = nsName(abc, m);
                if (ns.equals(nsn)) return i;
            } catch (Exception e) {}
        }
        return -1;
    }

    public static void main(String[] args) throws Exception {
        if (args.length < 2) {
            System.err.println("Usage: HookEnterFrame <in.swf> <out.swf>");
            System.exit(2);
        }
        String inPath = args[0];
        String outPath = args[1];
        SWF swf;
        try (FileInputStream fis = new FileInputStream(inPath)) { swf = new SWF(fis, false); }
        ABC abc = swf.getAbcList().get(0).getABC();

        TraitClass main = null;
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))) {
            Trait t = sp.getPublicTrait();
            if (t instanceof TraitClass) { main = (TraitClass) t; break; }
        }
        if (main == null) throw new RuntimeException("Main not found");
        ClassInfo ci = abc.class_info.get(main.class_info);
        InstanceInfo ii = abc.instance_info.get(main.class_info);

        MethodBody body = null;
        for (Trait tr : ii.instance_traits.traits) {
            String n = traitName(abc, tr);
            if (!"enterFrameTick".equals(n)) continue;
            if (tr instanceof TraitMethodGetterSetter) {
                TraitMethodGetterSetter tm = (TraitMethodGetterSetter) tr;
                body = abc.findBody(tm.method_info);
                System.out.println("Found enterFrameTick method_info=" + tm.method_info);
            }
        }
        if (body == null) throw new RuntimeException("enterFrameTick body not found");

        String hookMethod = args.length > 2 && !args[2].equals("notry") ? args[2] : "tasOnTick";
        // allow: args[2]=notry, args[2]=methodName, args[3]=notry
        boolean noTryFlag = (args.length > 2 && "notry".equals(args[2])) || (args.length > 3 && "notry".equals(args[3]));
        if (args.length > 2 && !args[2].equals("notry")) hookMethod = args[2];
        int tasOnTickMn = findQName(abc, "", hookMethod);
        int mainMn = findQName(abc, "src", "Main");
        System.out.println(hookMethod + " multiname idx=" + tasOnTickMn);
        System.out.println("Main multiname idx=" + mainMn);
        if (tasOnTickMn < 0) throw new RuntimeException(hookMethod + " multiname not found - were TAS traits merged?");
        if (mainMn < 0) throw new RuntimeException("Main multiname not found");

        AVM2Code code = body.getCode();

        // Check if already hooked
        for (int i = 0; i < code.code.size(); i++) {
            AVM2Instruction ins = code.code.get(i);
            if (ins.definition.instructionCode == AVM2Instructions.CallPropVoid && ins.operands.length >= 2 && ins.operands[0] == tasOnTickMn) {
                System.out.println("Already hooked at instruction " + i);
                return;
            }
        }

        int insertPos = 0;
        if (code.code.size() >= 2
            && code.code.get(0).definition.instructionCode == AVM2Instructions.GetLocal0
            && code.code.get(1).definition.instructionCode == AVM2Instructions.PushScope) {
            insertPos = 2;
        }
        System.out.println("Inserting hook at position " + insertPos + " (code size " + code.code.size() + ")");

        // Instructions: getlex Main; callpropvoid tasOnTick,0; jump over pop; pop (handler)
        AVM2Instruction getLex = new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn});
        AVM2Instruction call = new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{tasOnTickMn, 0});
        AVM2Instruction jump = new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0}); // fixed up below
        AVM2Instruction pop = new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{});

        // Use insertInstruction so offsets/jumps are adjusted
        code.insertInstruction(insertPos, getLex, body);
        code.insertInstruction(insertPos + 1, call, body);
        code.insertInstruction(insertPos + 2, jump, body);
        code.insertInstruction(insertPos + 3, pop, body);

        // Fix jump to skip over pop (target = instruction after pop)
        AVM2Instruction jumpIns = code.code.get(insertPos + 2);
        AVM2Instruction popIns = code.code.get(insertPos + 3);
        AVM2Instruction afterPop = code.code.get(insertPos + 4);
        long jumpEnd = jumpIns.getAddress() + 4; // jump is 1 + 3 bytes
        long targetAddr = afterPop.getAddress();
        jumpIns.operands[0] = (int)(targetAddr - jumpEnd);

        boolean noTry = noTryFlag;
        if (!noTry) {
            // Add try/catch so a tasOnTick error doesn't kill enterFrameTick
            ABCException ex = new ABCException();
            ex.start = (int) code.code.get(insertPos).getAddress();      // getlex
            ex.end = (int) code.code.get(insertPos + 2).getAddress();    // jump (exclusive)
            ex.target = (int) popIns.getAddress();                       // pop handler
            ex.type_index = 0; // any
            ex.name_index = 0;
            List<ABCException> exList = new ArrayList<ABCException>();
            if (body.exceptions != null) {
                for (ABCException e : body.exceptions) exList.add(e);
            }
            exList.add(ex);
            body.exceptions = exList.toArray(new ABCException[0]);
        } else {
            System.out.println("NO TRY/CATCH (debug mode)");
        }

        if (body.max_stack < 2) body.max_stack = 2;
        body.max_scope_depth = Math.max(body.max_scope_depth, body.init_scope_depth + 2);

        body.setCode(code);
        body.setModified();

        System.out.println("Hook inserted with try/catch. New code size: " + code.code.size());
        Object tag = swf.getAbcList().get(0);
        if (tag instanceof com.jpexs.decompiler.flash.tags.DoABC2Tag) ((com.jpexs.decompiler.flash.tags.DoABC2Tag)tag).setModified(true);
        else if (tag instanceof com.jpexs.decompiler.flash.tags.DoABCTag) ((com.jpexs.decompiler.flash.tags.DoABCTag)tag).setModified(true);
        try (FileOutputStream fos = new FileOutputStream(outPath)) { swf.saveTo(fos); }
        System.out.println("Saved: " + outPath + " (" + new File(outPath).length() + " bytes)");
    }
}
