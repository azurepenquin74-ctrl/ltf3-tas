import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.*; import java.nio.file.*; import java.util.*;

public class PatchBridgeCmdRaw {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static void patchS24(byte[] bytes, int pos, int value){ bytes[pos]=(byte)(value&0xFF); bytes[pos+1]=(byte)((value>>8)&0xFF); bytes[pos+2]=(byte)((value>>16)&0xFF); }
    static int indexOf(byte[] hay, byte[] needle, int start){
        outer: for(int i=start;i<=hay.length-needle.length;i++){ for(int j=0;j<needle.length;j++){ if(hay[i+j]!=needle[j]) continue outer; } return i; }
        return -1;
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        byte[] swfBytes = Files.readAllBytes(new File(in).toPath());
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

                // Original code bytes
                byte[] orig = body.getCodeBytes();

                // Build new code
                AVM2Code code = new AVM2Code(); code.code = new ArrayList<AVM2Instruction>();
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //0
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{})); //1
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //2
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{1532})); //3
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushFalse, new int[]{})); //4
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //5 -> 18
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
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn})); //18
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{availMn})); //19
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0})); //20 -> 40
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn})); //21
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{addStr})); //22
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1})); //23
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //24
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{1532})); //25
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallProperty, new int[]{callMn, 3})); //26
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ConvertI, new int[]{})); //27
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetLocal2, new int[]{})); //28
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); //29
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1})); //30
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //31 -> 35
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //32
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{1597, 0})); //33 pause
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0})); //34 -> 40
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); //35
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{2})); //36
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //37 -> 40
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //38
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{1596, 0})); //39 resume
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{})); //40

                body.max_stack = 5; body.max_regs = 3;
                body.init_scope_depth = 9; body.max_scope_depth = 10;
                body.traits = body.traits != null ? body.traits : new Traits();
                body.exceptions = new ABCException[0];
                body.setCode(code);
                AVM2Code c2 = body.getCode();
                byte[] neu = body.getCodeBytes();
                int a5 = (int)c2.code.get(5).getAddress();
                int a18 = (int)c2.code.get(18).getAddress();
                int a20 = (int)c2.code.get(20).getAddress();
                int a31 = (int)c2.code.get(31).getAddress();
                int a34 = (int)c2.code.get(34).getAddress();
                int a35 = (int)c2.code.get(35).getAddress();
                int a37 = (int)c2.code.get(37).getAddress();
                int a40 = (int)c2.code.get(40).getAddress();
                patchS24(neu, a5+1, a18 - (a5+4));
                patchS24(neu, a20+1, a40 - (a20+4));
                patchS24(neu, a31+1, a35 - (a31+4));
                patchS24(neu, a34+1, a40 - (a34+4));
                patchS24(neu, a37+1, a40 - (a37+4));

                // Binary replace in SWF: only if same length (must be same)
                // If different length, fall back to FFDec save but with raw bytes hack won't work.
                System.out.println("origLen="+orig.length+" newLen="+neu.length);
                if (orig.length != neu.length) {
                    System.out.println("LENGTH MISMATCH - cannot raw patch safely");
                    // Fallback: write neu as a file for manual use
                    Files.write(new File(out+".newbody.bin").toPath(), neu);
                    Files.write(new File(out+".origbody.bin").toPath(), orig);
                    System.out.println("Wrote body bins");
                    return;
                }
                int pos = indexOf(swfBytes, orig, 0);
                if (pos < 0) throw new RuntimeException("orig body bytes not found in swf");
                int pos2 = indexOf(swfBytes, orig, pos+1);
                if (pos2 >= 0) throw new RuntimeException("orig body bytes not unique");
                System.arraycopy(neu, 0, swfBytes, pos, neu.length);
                Files.write(new File(out).toPath(), swfBytes);
                System.out.println("Raw-patched SWF saved to "+out);
                found=true;
            }
        }
        if(!found) throw new RuntimeException("not found");
    }
}
