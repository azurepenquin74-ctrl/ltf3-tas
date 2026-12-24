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

public class PatchProfileInit {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static void patchS24(byte[] bytes, int pos, int value){ bytes[pos]=(byte)(value&0xFF); bytes[pos+1]=(byte)((value>>8)&0xFF); bytes[pos+2]=(byte)((value>>16)&0xFF); }
    static int indexOf(byte[] hay, byte[] needle, int start){ outer: for(int i=start;i<=hay.length-needle.length;i++){ for(int j=0;j<needle.length;j++){ if(hay[i+j]!=needle[j]) continue outer; } return i; } return -1; }
    static boolean isBranch(AVM2Instruction ins){ String nm=ins.definition.instructionName; if("lookupswitch".equals(nm)) return false; return nm.startsWith("if") || nm.equals("jump"); }

    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
            for(Trait t: lists){
                String n=mn(abc,t.name_index);
                if(!"initProfileState".equals(n)) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info); MethodInfo mi=abc.method_info.get(tm.method_info);
                if(body==null||mi==null) continue;

                AVM2Code orig = body.getCode();
                List<AVM2Instruction> origList = orig.code;
                int origSize = origList.size();
                Map<Integer,Integer> targetIndex = new HashMap<Integer,Integer>();
                for(int i=0;i<origSize;i++){
                    AVM2Instruction ins = origList.get(i);
                    if("lookupswitch".equals(ins.definition.instructionName)) throw new RuntimeException("lookupswitch not supported");
                    if(!isBranch(ins)) continue;
                    long targetAddr = ins.getTargetAddress();
                    int ti = -1;
                    for(int j=0;j<origSize;j++){ if(origList.get(j).getAddress() == targetAddr){ ti=j; break; } }
                    if(ti<0) {
                        if(targetAddr == origList.get(origSize-1).getAddress() + origList.get(origSize-1).getBytesLength()) ti = origSize;
                        else throw new RuntimeException("jump target not found for ins "+i+" target="+targetAddr+" at="+ins.getAddress());
                    }
                    targetIndex.put(i, ti);
                }

                AVM2Code code = new AVM2Code(); code.code = new ArrayList<AVM2Instruction>();
                for(int i=0;i<origSize;i++){ AVM2Instruction o=origList.get(i); int[] ops=o.operands==null?new int[0]:o.operands.clone(); code.code.add(new AVM2Instruction(0,o.definition,ops)); }
                int lastRet = -1;
                for(int i=code.code.size()-1;i>=0;i--){ if("returnvoid".equals(code.code.get(i).definition.instructionName)){ lastRet=i; break; } }
                if(lastRet < 0) throw new RuntimeException("no returnvoid");

                // remap jumps targeting lastRet -> will become bridge start
                int bridgeStartIdx = lastRet; // we insert before lastRet
                // but easier: replace lastRet with bridge then returnvoid
                // Build bridge instructions
                List<AVM2Instruction> bridge = new ArrayList<AVM2Instruction>();
                // get ProfileState.instance -> local 13
                bridge.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{13}));
                bridge.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{9702}));
                bridge.add(new AVM2Instruction(0, AVM2Instructions.Coerce, new int[]{13}));
                bridge.add(new AVM2Instruction(0, AVM2Instructions.SetLocal, new int[]{13}));
                int[] flags = new int[]{1470,1471,1472,1473,1474,1475,1476,1477,1478,1479,1480,1481,1482,1483,1484,1485,1486,1487,1510,1511};
                for(int f: flags){
                    bridge.add(new AVM2Instruction(0, AVM2Instructions.GetLocal, new int[]{13}));
                    bridge.add(new AVM2Instruction(0, AVM2Instructions.PushTrue, new int[]{}));
                    bridge.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{f}));
                }

                // Insert bridge before lastRet
                for(Map.Entry<Integer,Integer> e : targetIndex.entrySet()){ if(e.getValue() == lastRet) e.setValue(bridgeStartIdx); }
                // actually lastRet stays as returnvoid but we insert before it; so targets to lastRet should now target bridgeStartIdx
                // shift: insert bridge at lastRet
                code.code.addAll(lastRet, bridge);
                // update targetIndex: any target > lastRet must shift by bridge.size() (none in this case since lastRet was end)
                // but targets that pointed to lastRet were remapped to bridgeStartIdx which is same numeric index; good.
                // Also any targets pointing to indices > lastRet (not possible here) would need shifting.

                // but we also need to fix targetIndex entries whose key > lastRet? no.
                // and we need to fix the fact we remapped values==lastRet to bridgeStartIdx (==lastRet) - that's identity.

                body.max_stack = Math.max(body.max_stack, 3);
                body.max_regs = Math.max(body.max_regs, 14);
                body.traits = body.traits != null ? body.traits : new Traits();
                if(body.exceptions != null && body.exceptions.length > 0) System.out.println("WARNING: exceptions present, dropping");
                body.exceptions = new ABCException[0];
                body.setCode(code);
                body.setModified();

                AVM2Code c2 = body.getCode();
                byte[] bytes = body.getCodeBytes();
                byte[] good = bytes.clone();
                // fix original jumps
                for(Map.Entry<Integer,Integer> e : targetIndex.entrySet()){
                    int insIdx = e.getKey();
                    int tgtIdx = e.getValue();
                    // adjust for insertion: instructions at >= lastRet shifted by bridge.size()
                    int actualInsIdx = insIdx > lastRet ? insIdx + bridge.size() : insIdx;
                    int actualTgtIdx = tgtIdx > lastRet ? tgtIdx + bridge.size() : tgtIdx;
                    // but wait - we remapped tgt==lastRet to bridgeStartIdx(==lastRet) above; so tgtIdx==lastRet means bridgeStartIdx
                    // bridgeStartIdx was lastRet before insertion, after insertion bridge starts at lastRet and returnvoid moved to lastRet+bridge.size()
                    // so a jump that wanted to go to lastRet (returnvoid) should now go to lastRet (bridge start) - yes.
                    // a jump that wanted to go to lastRet as sentinel (origSize) - we didn't map sentinel to lastRet except maybe not needed.
                    AVM2Instruction ins = c2.code.get(actualInsIdx);
                    if(!isBranch(ins)) continue;
                    int targetAddr = (int)c2.code.get(actualTgtIdx).getAddress();
                    int off = targetAddr - ((int)ins.getAddress() + ins.getBytesLength());
                    patchS24(good, (int)ins.getAddress()+1, off);
                }

                // save patched bytes via binary replace
                Object tag=swf.getAbcList().get(0);
                if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
                else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
                String tmp = out + ".tmp.swf";
                String tmp2 = out + ".tmp2.swf";
                try(FileOutputStream fos=new FileOutputStream(tmp)){ swf.saveTo(fos); }
                SWF swf2; try(FileInputStream fis=new FileInputStream(tmp)){ swf2=new SWF(fis,false);} 
                swf2.compression = SWFCompression.NONE;
                try(FileOutputStream fos=new FileOutputStream(tmp2)){ swf2.saveTo(fos); }
                byte[] swfBytes = Files.readAllBytes(new File(tmp2).toPath());
                int pos = indexOf(swfBytes, bytes, 0);
                if(pos < 0) throw new RuntimeException("body bytes not found");
                int pos2 = indexOf(swfBytes, bytes, pos+1);
                if(pos2 >= 0) throw new RuntimeException("body bytes not unique");
                System.arraycopy(good,0,swfBytes,pos,good.length);
                Files.write(new File(out).toPath(), swfBytes);
                new File(tmp).delete(); new File(tmp2).delete();
                System.out.println("Patched initProfileState and saved "+out);
                found=true;
            }
        }
        if(!found) throw new RuntimeException("not found");
    }
}
