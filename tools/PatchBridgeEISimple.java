import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import com.jpexs.decompiler.flash.tags.DoABC2Tag;
import com.jpexs.decompiler.flash.tags.DoABCTag;
import java.io.*; import java.util.*;

public class PatchBridgeEISimple {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static void patchS24(byte[] bytes, int pos, int value){ bytes[pos]=(byte)(value&0xFF); bytes[pos+1]=(byte)((value>>8)&0xFF); bytes[pos+2]=(byte)((value>>16)&0xFF); }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        int addStr=-1; for(int i=1;i<abc.constants.getStringCount();i++){ if("add".equals(abc.constants.getString(i))){ addStr=i; break; } }
        int eiMn=-1, availMn=-1, callMn=-1;
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue; if(m.kind!=Multiname.QNAME&&m.kind!=Multiname.QNAMEA) continue;
            try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} 
                if("ExternalInterface".equals(n) && "flash.external".equals(ns)) eiMn=i;
                if(ns.isEmpty() && "available".equals(n)) availMn=i;
                if(ns.isEmpty() && "call".equals(n)) callMn=i;
            }catch(Exception e){}
        }
        if(addStr<0||eiMn<0||availMn<0||callMn<0) throw new RuntimeException("missing");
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
                // original
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{1532}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushFalse, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //5 -> 18
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{13}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{9702}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{1462}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{13}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{9702}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{1462}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{2198}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Add, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{2198}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{9925}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{1638, 0}));
                // bridge (no try): ExternalInterface.call("add", 1, this.gamePaused)
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn})); //18
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{availMn})); //19
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0})); //20 -> 28
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn})); //21
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{addStr})); //22
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1})); //23 sig
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //24
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{1532})); //25 gamePaused
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallProperty, new int[]{callMn, 3})); //26
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{})); //27
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{})); //28

                body.max_stack = 4; body.max_regs = 2;
                body.init_scope_depth = 9; body.max_scope_depth = 10;
                body.traits = body.traits != null ? body.traits : new Traits();
                body.exceptions = new ABCException[0];
                body.setCode(code);
                AVM2Code c2 = body.getCode();
                // fix offsets (hardcoded for this layout)
                c2.code.get(5).operands[0] = 32;  // ifne -> 18
                c2.code.get(20).operands[0] = 17; // iffalse -> 28 (70 - (49+4)=17)
                body.setCode(c2);
                // patch raw bytes too (FFDec may normalize)
                byte[] bytes = body.getCodeBytes();
                patchS24(bytes, 7+1, 32);
                patchS24(bytes, 49+1, 17);
                java.lang.reflect.Field cb = MethodBody.class.getDeclaredField("codeBytes");
                cb.setAccessible(true); cb.set(body, bytes);
                java.lang.reflect.Field cf = MethodBody.class.getDeclaredField("code");
                cf.setAccessible(true); cf.set(body, null);
                body.getCode(); // reparse
                body.exceptions = new ABCException[0];
                body.setModified();
                mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION; mi.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS; mi.flags &= ~MethodInfo.FLAG_NEED_REST;
                System.out.println("Patched onEachSecond (simple EI heartbeat, no try)");
                found=true;
            }
        }
        if(!found) throw new RuntimeException("not found");
        Object tag=swf.getAbcList().get(0);
        if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
        else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}
