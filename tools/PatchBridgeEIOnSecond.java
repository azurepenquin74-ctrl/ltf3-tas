import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import com.jpexs.decompiler.flash.tags.DoABC2Tag;
import com.jpexs.decompiler.flash.tags.DoABCTag;
import java.io.*;
import java.util.*;

public class PatchBridgeEIOnSecond {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static void patchS24(byte[] bytes, int pos, int value){
        bytes[pos] = (byte)(value & 0xFF);
        bytes[pos+1] = (byte)((value >> 8) & 0xFF);
        bytes[pos+2] = (byte)((value >> 16) & 0xFF);
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        int addStr=-1;
        for(int i=1;i<abc.constants.getStringCount();i++){ if("add".equals(abc.constants.getString(i))){ addStr=i; break; } }
        int eiMn=-1, availMn=-1, callMn=-1;
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue; if(m.kind!=Multiname.QNAME&&m.kind!=Multiname.QNAMEA) continue;
            try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} 
                if("ExternalInterface".equals(n) && "flash.external".equals(ns)) eiMn=i;
                if(ns.isEmpty() && "available".equals(n)) availMn=i;
                if(ns.isEmpty() && "call".equals(n)) callMn=i;
            }catch(Exception e){}
        }
        if(addStr<0||eiMn<0||availMn<0||callMn<0) throw new RuntimeException("missing constants add="+addStr+" ei="+eiMn+" avail="+availMn+" call="+callMn);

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
                // original body
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //0
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{})); //1
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //2
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{1532})); //3
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushFalse, new int[]{})); //4
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //5 -> fixed to 18
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{13})); //6
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{9702})); //7
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{1462})); //8
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{13})); //9
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{9702})); //10
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{1462})); //11
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{2198})); //12
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1})); //13
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Add, new int[]{})); //14
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{2198})); //15
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{9925})); //16
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{1638, 0})); //17
                // bridge
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn})); //18
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{availMn})); //19
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0})); //20 -> ret (43)
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn})); //21
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{addStr})); //22
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1})); //23 sig
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //24
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{1532})); //25 gamePaused
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallProperty, new int[]{callMn, 3})); //26
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ConvertI, new int[]{})); //27
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetLocal2, new int[]{})); //28
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{1})); //29 -> 31
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{})); //30 catch target
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0})); //31 -> 43 ret
                // dispatch cmd
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); //32
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1})); //33
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //34 -> 38
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //35
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{1597, 0})); //36 pauseGame
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0})); //37 -> 43
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); //38
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{2})); //39
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //40 -> 43
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //41
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{1596, 0})); //42 resumeGame
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{})); //43

                body.max_stack = 5; body.max_regs = 3;
                body.init_scope_depth = 9; body.max_scope_depth = 10;
                body.traits = body.traits != null ? body.traits : new Traits();
                body.exceptions = new ABCException[0];
                body.setCode(code);
                AVM2Code c2 = body.getCode();
                c2.code.get(5).operands[0] = 32;
                c2.code.get(20).operands[0] = 55;
                c2.code.get(29).operands[0] = 1;
                c2.code.get(31).operands[0] = 28;
                c2.code.get(34).operands[0] = 9;
                c2.code.get(37).operands[0] = 12;
                c2.code.get(40).operands[0] = 5;
                body.setCode(c2);
                // Patch raw bytes to prevent FFDec from "fixing" jumps
                byte[] bytes = body.getCodeBytes();
                patchS24(bytes, 7+1, 32);   // ifne idx5
                patchS24(bytes, 49+1, 55);  // iffalse idx20
                patchS24(bytes, 71+1, 1);   // jump idx29
                patchS24(bytes, 76+1, 28);  // jump idx31
                patchS24(bytes, 83+1, 9);   // ifne idx34
                patchS24(bytes, 92+1, 12);  // jump idx37
                patchS24(bytes, 99+1, 5);   // ifne idx40
                // set bytes directly and force code reparsed
                java.lang.reflect.Field cb = MethodBody.class.getDeclaredField("codeBytes");
                cb.setAccessible(true);
                cb.set(body, bytes);
                java.lang.reflect.Field cf = MethodBody.class.getDeclaredField("code");
                cf.setAccessible(true);
                cf.set(body, null);
                body.getCode(); // reparse from bytes
                ABCException ex = new ABCException();
                ex.start = 53; ex.end = 71; ex.target = 75; ex.type_index = 0; ex.name_index = 0;
                body.exceptions = new ABCException[]{ex};
                body.setModified();
                mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION; mi.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS; mi.flags &= ~MethodInfo.FLAG_NEED_REST;
                System.out.println("Patched onEachSecond with EI bridge + cmd dispatch");
                found=true;
            }
        }
        if(!found) throw new RuntimeException("onEachSecond not found");
        Object tag=swf.getAbcList().get(0);
        if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
        else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}
