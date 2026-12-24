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

public class PatchBridgeEnterFrame {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static void patchS24(byte[] bytes, int pos, int value){ bytes[pos]=(byte)(value&0xFF); bytes[pos+1]=(byte)((value>>8)&0xFF); bytes[pos+2]=(byte)((value>>16)&0xFF); }
    static int indexOf(byte[] hay, byte[] needle, int start){ outer: for(int i=start;i<=hay.length-needle.length;i++){ for(int j=0;j<needle.length;j++){ if(hay[i+j]!=needle[j]) continue outer; } return i; } return -1; }
    static boolean isBranch(AVM2Instruction ins){
        String nm = ins.definition.instructionName;
        if("lookupswitch".equals(nm)) return false;
        return nm.startsWith("if") || nm.equals("jump");
    }
    static void main2(String[] args) throws Exception {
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
                if(!"enterFrameTick".equals(n)) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info); MethodInfo mi=abc.method_info.get(tm.method_info);
                if(body==null||mi==null) continue;

                AVM2Code orig = body.getCode();
                List<AVM2Instruction> origList = orig.code;
                int origSize = origList.size();
                // Build target map: for each branch ins index -> target instruction index
                Map<Integer,Integer> targetIndex = new HashMap<Integer,Integer>();
                for(int i=0;i<origSize;i++){
                    AVM2Instruction ins = origList.get(i);
                    if("lookupswitch".equals(ins.definition.instructionName)) throw new RuntimeException("lookupswitch not supported");
                    if(!isBranch(ins)) continue;
                    long targetAddr = ins.getTargetAddress();
                    int ti = -1;
                    for(int j=0;j<origSize;j++){ if(origList.get(j).getAddress() == targetAddr){ ti=j; break; } }
                    if(ti<0) {
                        // maybe points to end (past last)
                        if(targetAddr == origList.get(origSize-1).getAddress() + origList.get(origSize-1).getBytesLength()) ti = origSize; // sentinel
                        else throw new RuntimeException("jump target not found for ins "+i+" target="+targetAddr);
                    }
                    targetIndex.put(i, ti);
                }

                // Build new code: original instructions (cloned) + bridge
                AVM2Code code = new AVM2Code(); code.code = new ArrayList<AVM2Instruction>();
                // clone original
                for(int i=0;i<origSize;i++){
                    AVM2Instruction o = origList.get(i);
                    int[] ops = o.operands==null? new int[0] : o.operands.clone();
                    code.code.add(new AVM2Instruction(0, o.definition, ops));
                }
                // remove final returnvoid(s) - we'll append and add one return
                // Find last returnvoid
                int lastRet = -1;
                for(int i=code.code.size()-1;i>=0;i--){ if("returnvoid".equals(code.code.get(i).definition.instructionName)){ lastRet=i; break; } }
                // Replace last returnvoid with our bridge start marker by inserting bridge before it
                // Actually keep it simple: append bridge, then returnvoid; and make original final return jump to bridge start.
                int bridgeStartIdx = code.code.size();
                // bridge: if (!EI.available) goto ret; cmd=call("add",1,this.gamePaused); dispatch
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn})); //b0
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{availMn})); //b1
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfFalse, new int[]{0})); //b2 -> ret
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn})); //b3
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{addStr})); //b4
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1})); //b5
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //b6
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{1532})); //b7
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallProperty, new int[]{callMn, 3})); //b8
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ConvertI, new int[]{})); //b9
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetLocal2, new int[]{})); //b10
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); //b11
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1})); //b12
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //b13 -> b17
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //b14
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{1597, 0})); //b15 pause
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0})); //b16 -> ret
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); //b17
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{2})); //b18
                code.code.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); //b19 -> ret
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); //b20
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{1596, 0})); //b21 resume
                int retIdx = code.code.size();
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{})); //ret

                // remap any jumps that targeted the final returnvoid to bridgeStart
                if(lastRet >= 0){
                    for(Map.Entry<Integer,Integer> e : targetIndex.entrySet()){
                        if(e.getValue() == lastRet) e.setValue(bridgeStartIdx);
                    }
                    code.code.set(lastRet, new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0}));
                    targetIndex.put(lastRet, bridgeStartIdx);
                }

                body.max_stack = Math.max(body.max_stack, 5);
                body.max_regs = Math.max(body.max_regs, 3);
                // keep existing init/max scope depth from body
                body.traits = body.traits != null ? body.traits : new Traits();
                // keep existing exceptions? they have byte offsets that will be wrong after rebuild.
                // For now drop exceptions (risky if method had try/catch)
                if(body.exceptions != null && body.exceptions.length > 0) {
                    System.out.println("WARNING: method has exceptions, dropping");
                }
                body.exceptions = new ABCException[0];
                body.setCode(code);
                body.setModified();

                // Fix jumps by binary patching
                AVM2Code c2 = body.getCode();
                byte[] bytes = body.getCodeBytes();
                // Fix original jumps
                for(Map.Entry<Integer,Integer> e : targetIndex.entrySet()){
                    int insIdx = e.getKey();
                    int tgtIdx = e.getValue();
                    AVM2Instruction ins = c2.code.get(insIdx);
                    if(!isBranch(ins)) continue;
                    int targetAddr;
                    if(tgtIdx == origSize) { // sentinel end -> map to bridgeStart
                        targetAddr = (int)c2.code.get(bridgeStartIdx).getAddress();
                    } else {
                        targetAddr = (int)c2.code.get(tgtIdx).getAddress();
                    }
                    int off = targetAddr - ((int)ins.getAddress() + ins.getBytesLength());
                    patchS24(bytes, (int)ins.getAddress()+1, off);
                }
                // Fix our bridge jumps
                int b2 = bridgeStartIdx + 2;
                int b13 = bridgeStartIdx + 13;
                int b16 = bridgeStartIdx + 16;
                int b19 = bridgeStartIdx + 19;
                patchS24(bytes, (int)c2.code.get(b2).getAddress()+1, (int)c2.code.get(retIdx).getAddress() - ((int)c2.code.get(b2).getAddress()+c2.code.get(b2).getBytesLength()));
                patchS24(bytes, (int)c2.code.get(b13).getAddress()+1, (int)c2.code.get(bridgeStartIdx+17).getAddress() - ((int)c2.code.get(b13).getAddress()+c2.code.get(b13).getBytesLength()));
                patchS24(bytes, (int)c2.code.get(b16).getAddress()+1, (int)c2.code.get(retIdx).getAddress() - ((int)c2.code.get(b16).getAddress()+c2.code.get(b16).getBytesLength()));
                patchS24(bytes, (int)c2.code.get(b19).getAddress()+1, (int)c2.code.get(retIdx).getAddress() - ((int)c2.code.get(b19).getAddress()+c2.code.get(b19).getBytesLength()));

                // apply raw bytes by binary patching saved SWF
                // (we'll use the same two-pass approach as PatchBridgeCmd)
                // Store patched body bytes for later
                Files.write(new File(out+".body.bin").toPath(), bytes);
                Files.write(new File(out+".badbody.bin").toPath(), body.getCodeBytes()); // unpatched
                mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION; mi.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS; mi.flags &= ~MethodInfo.FLAG_NEED_REST;
                System.out.println("Prepared enterFrameTick patch orig="+origSize+" new="+c2.code.size());
                found=true;
            }
        }
        if(!found) throw new RuntimeException("not found");
        Object tag=swf.getAbcList().get(0);
        if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
        else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved pass1 "+out);
    }

    public static void main(String[] args) throws Exception {
        String tmp = args[1] + ".tmp.swf";
        String tmp2 = args[1] + ".tmp2.swf";
        main2(new String[]{args[0], tmp});
        // decompress
        SWF swf; try(FileInputStream fis=new FileInputStream(tmp)){ swf=new SWF(fis,false);} 
        swf.compression = SWFCompression.NONE;
        try(FileOutputStream fos=new FileOutputStream(tmp2)){ swf.saveTo(fos); }
        // binary patch
        byte[] swfBytes = Files.readAllBytes(new File(tmp2).toPath());
        byte[] bad = Files.readAllBytes(new File(tmp+".badbody.bin").toPath());
        byte[] good = Files.readAllBytes(new File(tmp+".body.bin").toPath());
        int pos = indexOf(swfBytes, bad, 0);
        if(pos < 0) throw new RuntimeException("body bytes not found in swf");
        int pos2 = indexOf(swfBytes, bad, pos+1);
        if(pos2 >= 0) throw new RuntimeException("body bytes not unique");
        System.arraycopy(good,0,swfBytes,pos,good.length);
        Files.write(new File(args[1]).toPath(), swfBytes);
        new File(tmp).delete(); new File(tmp2).delete();
        new File(tmp+".badbody.bin").delete(); new File(tmp+".body.bin").delete();
        System.out.println("Saved "+args[1]);
    }
}
