import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import com.jpexs.decompiler.flash.tags.DoABC2Tag;
import com.jpexs.decompiler.flash.tags.DoABCTag;
import com.jpexs.decompiler.flash.SWFCompression;
import java.io.*; import java.nio.file.*; import java.util.*;

public class PatchBridgeCmd {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static void patchS24(byte[] bytes, int pos, int value){ bytes[pos]=(byte)(value&0xFF); bytes[pos+1]=(byte)((value>>8)&0xFF); bytes[pos+2]=(byte)((value>>16)&0xFF); }
    static int indexOf(byte[] hay, byte[] needle, int start){
        outer: for(int i=start;i<=hay.length-needle.length;i++){ for(int j=0;j<needle.length;j++){ if(hay[i+j]!=needle[j]) continue outer; } return i; }
        return -1;
    }
    static String nsOf(ABC abc, Multiname m){ try{ if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) return abc.constants.getString(ni);} }catch(Exception e){} return ""; }
    static int findQ(ABC abc,String ns,String name){
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            if(m.kind!=Multiname.QNAME && m.kind!=Multiname.QNAMEA) continue;
            if(name.equals(mn(abc,i)) && ns.equals(nsOf(abc,m))) return i;
        }
        return -1;
    }
    static int req(ABC abc,String ns,String name){ int i=findQ(abc,ns,name); if(i<0) throw new RuntimeException("missing multiname "+ns+":"+name); return i; }
    static boolean isGetLocal2(AVM2Instruction ins){ return "getlocal2".equals(ins.definition.instructionName); }
    static boolean isPushByte(AVM2Instruction ins, int v){ return "pushbyte".equals(ins.definition.instructionName) && ins.operands!=null && ins.operands.length>0 && ins.operands[0]==v; }
    static boolean isIfNe(AVM2Instruction ins){ return "ifne".equals(ins.definition.instructionName); }
    static boolean isJump(AVM2Instruction ins){ return "jump".equals(ins.definition.instructionName); }

    static void applyPatch(String in, String out) throws Exception {
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        int addStr=abc.constants.addString("add");
        int eiMn=req(abc,"flash.external","ExternalInterface");
        int availMn=req(abc,"","available");
        int callMn=req(abc,"","call");
        int pausedMn=req(abc,"","gamePaused");
        int psMn=req(abc,"src.system","ProfileState");
        int instanceMn=req(abc,"","instance");
        int statsMn=req(abc,"","stats");
        int totalPlayTimeMn=req(abc,"","totalPlayTime");
        int eachSecondSignalMn=req(abc,"","eachSecondSignal");
        int dispatchMn=req(abc,"","dispatch");
        int speedAllowedMn=req(abc,"src:Main","speedChangeAllowed");
        int totalDaysMn=req(abc,"","totalDays");
        int totalGamesStartedMn=req(abc,"","totalGamesStarted");
        int pauseGameMn=req(abc,"","pauseGame");
        int resumeGameMn=req(abc,"","resumeGame");
        int optionQualityMn=req(abc,"","optionQuality");
        int optionShopAnimMn=req(abc,"","optionShopAnimation");
        int optionEnableShopAnimMn=req(abc,"","optionEnableShopAnim");
        int optionEnableTransitionMn=req(abc,"","optionEnableTransition");
        int optionConfirmSaveDeletionMn=req(abc,"","optionConfirmSaveDeletion");
        int str8x8=abc.constants.addString("8x8");
        int strOff=abc.constants.addString("Off");
        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
            for(Trait t: lists){
                String n=mn(abc,t.name_index);
                if(!"onEachSecond".equals(n)) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info); MethodInfo mi=abc.method_info.get(tm.method_info);
                if(body==null||mi==null) continue;
                AVM2Code code = new AVM2Code(); code.code = new ArrayList<AVM2Instruction>();
                // 0-4 prologue + pause check
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{pausedMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushFalse, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //5 ->18
                // 6-17 increment stats.totalPlayTime when not paused
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{psMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{instanceMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{statsMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{psMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{instanceMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{statsMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{totalPlayTimeMn})); // totalPlayTime
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Add, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{totalPlayTimeMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eachSecondSignalMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{dispatchMn, 0}));
                // 18-20 ExternalInterface.available
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn})); //18
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{availMn})); //19
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0})); //20 ->RET
                // 21+ call add(sig, paused, totalDays, totalPlayTime)
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn})); //21
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{addStr})); //22
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1})); //23 sig
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //24
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{pausedMn})); //25 paused
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{psMn})); //26
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{instanceMn})); //27
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{statsMn})); //28 stats
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{totalDaysMn})); //29 totalDays
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{psMn})); //30
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{instanceMn})); //31
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{statsMn})); //32
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{totalPlayTimeMn})); //33 totalPlayTime
                // cutsceneActive = !this.speedChangeAllowed
                // Main.speedChangeAllowed (getter) scans mainLayer+parentLayer for
                // Cutscene/VideoCutscene/CutsceneReplay(/InputBox) and returns false when found.
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{speedAllowedMn})); // speedChangeAllowed
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Not, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{psMn})); // stats.totalGamesStarted
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{instanceMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{statsMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{totalGamesStartedMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallProperty, new int[]{callMn, 7})); // was 6
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ConvertI, new int[]{})); //35
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetLocal2, new int[]{})); //36
                // cmd == 1 pause
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); //37
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1})); //38
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //39 ->43
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //40
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{pauseGameMn, 0})); //41 pause
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0})); //42 ->RET
                // cmd == 2 resume
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); //43
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{2})); //44
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //45 ->49
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //46
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{resumeGameMn, 0})); //47 resume
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0})); //48 ->RET
                // cmd == 4 fast settings
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); //49
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{4})); //50
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //51 ->RET
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{psMn})); //52
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{instanceMn})); //53
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Coerce, new int[]{psMn})); //54
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetLocal3, new int[]{})); //55
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal3, new int[]{})); //56
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{str8x8})); //57 "8x8"
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{optionQualityMn})); //58 optionQuality
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal3, new int[]{})); //59
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{strOff})); //60 "Off"
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{optionShopAnimMn})); //61 optionShopAnimation
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal3, new int[]{})); //62
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushFalse, new int[]{})); //63
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{optionEnableShopAnimMn})); //64 optionEnableShopAnim
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal3, new int[]{})); //65
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushFalse, new int[]{})); //66
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{optionEnableTransitionMn})); //67 optionEnableTransition
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal3, new int[]{})); //68
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushFalse, new int[]{})); //69
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{optionConfirmSaveDeletionMn})); //70 optionConfirmSaveDeletion
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{})); //71 RET

                body.max_stack = 12; body.max_regs = 4; body.init_scope_depth = 9; body.max_scope_depth = 10;
                body.traits = body.traits != null ? body.traits : new Traits();
                body.exceptions = new ABCException[0];
                body.setCode(code);
                body.setModified();
                mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION; mi.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS; mi.flags &= ~MethodInfo.FLAG_NEED_REST;
                System.out.println("Patched onEachSecond (FFDec pass)");
                found=true;
            }
        }
        if(!found) throw new RuntimeException("not found");
        Object tag=swf.getAbcList().get(0);
        if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
        else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
    }

    static void fixJumps(String in, String out) throws Exception {
        byte[] swfBytes = Files.readAllBytes(new File(in).toPath());
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
            for(Trait t: lists){
                String n=mn(abc,t.name_index);
                if(!"onEachSecond".equals(n)) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info);
                if(body==null) continue;
                AVM2Code c2 = body.getCode();
                List<AVM2Instruction> ins = c2.code;
                byte[] bad = body.getCodeBytes();
                byte[] good = bad.clone();

                int a5=-1,a18=-1,a20=-1,a39=-1,a42=-1,a43i=-1,a45=-1,a48=-1,a49i=-1,a51=-1,aRet=-1;
                aRet = ins.size()-1; // ReturnVoid
                for(int i=0;i<ins.size();i++){
                    if(a5<0 && isIfNe(ins.get(i)) && i==5) a5=i;
                    if("iffalse".equals(ins.get(i).definition.instructionName) && a20<0) a20=i;
                    if(isGetLocal2(ins.get(i)) && i+2 < ins.size() && isPushByte(ins.get(i+1),1) && isIfNe(ins.get(i+2)) && a39<0){ a39=i+2; }
                    if(isGetLocal2(ins.get(i)) && i+2 < ins.size() && isPushByte(ins.get(i+1),2) && isIfNe(ins.get(i+2)) && a45<0){ a45=i+2; a43i=i; }
                    if(isGetLocal2(ins.get(i)) && i+2 < ins.size() && isPushByte(ins.get(i+1),4) && isIfNe(ins.get(i+2)) && a51<0){ a51=i+2; a49i=i; }
                }
                // jumps after the cmd blocks
                for(int i=0;i<ins.size();i++){
                    if(isJump(ins.get(i)) && i==a39+3) a42=i;
                    if(isJump(ins.get(i)) && i==a45+3) a48=i;
                }
                // a18 is the instruction at index 18 (GetLex eiMn) in our known layout; but compute by finding first GetLex after the CallPropVoid(1638,0)
                for(int i=0;i<ins.size();i++){
                    if("callpropvoid".equals(ins.get(i).definition.instructionName) && i+1<ins.size() && "getlex".equals(ins.get(i+1).definition.instructionName)){ a18=i+1; break; }
                }
                if(a5<0||a18<0||a20<0||a39<0||a42<0||a43i<0||a45<0||a48<0||a49i<0||a51<0) throw new RuntimeException("jump anchors not found a5="+a5+" a18="+a18+" a20="+a20+" a39="+a39+" a42="+a42+" a43="+a43i+" a45="+a45+" a48="+a48+" a49="+a49i+" a51="+a51);

                int A5=(int)ins.get(a5).getAddress();
                int A18=(int)ins.get(a18).getAddress();
                int A20=(int)ins.get(a20).getAddress();
                int A39=(int)ins.get(a39).getAddress();
                int A42=(int)ins.get(a42).getAddress();
                int A43=(int)ins.get(a43i).getAddress();
                int A45=(int)ins.get(a45).getAddress();
                int A48=(int)ins.get(a48).getAddress();
                int A49=(int)ins.get(a49i).getAddress();
                int A51=(int)ins.get(a51).getAddress();
                int AR=(int)ins.get(aRet).getAddress();

                patchS24(good, A5+1, A18 - (A5+4));
                patchS24(good, A20+1, AR - (A20+4));
                patchS24(good, A39+1, A43 - (A39+4));
                patchS24(good, A42+1, AR - (A42+4));
                patchS24(good, A45+1, A49 - (A45+4));
                patchS24(good, A48+1, AR - (A48+4));
                patchS24(good, A51+1, AR - (A51+4));

                byte[] prefix = new byte[]{(byte)0xD0,0x30,(byte)0xD0,0x66,(byte)0xFC,0x0B,0x27,0x14};
                byte[] sig = new byte[Math.min(64, bad.length)];
                System.arraycopy(bad,0,sig,0,sig.length);
                int pos = indexOf(swfBytes, sig, 0);
                if (pos < 0) {
                    pos = indexOf(swfBytes, prefix, 0);
                    if (pos < 0) throw new RuntimeException("body bytes not found by prologue");
                }
                int pos2 = indexOf(swfBytes, sig.length>=64?sig:prefix, pos+1);
                if (pos2 >= 0) throw new RuntimeException("body bytes not unique");
                System.arraycopy(good, 0, swfBytes, pos, good.length);
                Files.write(new File(out).toPath(), swfBytes);
                System.out.println("Fixed jumps and saved "+out);
                found=true;
            }
        }
        if(!found) throw new RuntimeException("not found");
    }

    static void decompressTo(String in, String out) throws Exception {
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        swf.compression = SWFCompression.NONE;
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
    }

    public static void main(String[] args) throws Exception {
        String tmp = args[1] + ".tmp.swf";
        String tmp2 = args[1] + ".tmp2.swf";
        applyPatch(args[0], tmp);
        decompressTo(tmp, tmp2);
        fixJumps(tmp2, args[1]);
        new File(tmp).delete();
        new File(tmp2).delete();
    }
}
