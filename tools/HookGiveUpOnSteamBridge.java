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

public class HookGiveUpOnSteamBridge {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static int findQName(ABC abc, String ns, String name) {
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) { Multiname m = abc.constants.getMultiname(i); if (m == null) continue; if (m.kind != Multiname.QNAME && m.kind != Multiname.QNAMEA) continue; try { int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue; String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);} if(ns.equals(nsn)) return i; } catch(Exception e){} } return -1; }
    static int findQNameAnyNsEmpty(ABC abc, String name) { int fallback=-1; for(int i=1;i<abc.constants.getMultinameCount();i++){ Multiname m=abc.constants.getMultiname(i); if(m==null) continue; if(m.kind!=Multiname.QNAME&&m.kind!=Multiname.QNAMEA) continue; try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue; String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);} if(nsn.isEmpty()) return i; if(fallback<0) fallback=i; }catch(Exception e){} } return fallback; }
    public static void main(String[] args) throws Exception {
        String inPath=args[0], outPath=args[1];
        SWF swf; try (FileInputStream fis=new FileInputStream(inPath)) { swf=new SWF(fis,false); }
        ABC abc = swf.getAbcList().get(0).getABC();
        int mainMn = findQName(abc, "src", "Main");
        int installMn = findQNameAnyNsEmpty(abc, "tasInstallBridge");
        if(mainMn<0||installMn<0) throw new RuntimeException("mn not found main="+mainMn+" install="+installMn);
        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
            for(Trait t: lists){
                String n=mn(abc,t.name_index);
                if(!"giveUpOnSteam".equals(n)) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t;
                MethodBody body=abc.findBody(tm.method_info); MethodInfo mi=abc.method_info.get(tm.method_info);
                if(body==null||mi==null) continue;
                AVM2Code code = body.getCode();
                int insertPos = (code.code.size()>=2 && code.code.get(0).definition.instructionCode==AVM2Instructions.GetLocal0 && code.code.get(1).definition.instructionCode==AVM2Instructions.PushScope) ? 2 : 0;
                AVM2Instruction g1=new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn});
                AVM2Instruction c1=new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{installMn, 0});
                AVM2Instruction jump=new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0});
                AVM2Instruction pop=new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{});
                code.insertInstruction(insertPos, g1, body);
                code.insertInstruction(insertPos+1, c1, body);
                code.insertInstruction(insertPos+2, jump, body);
                code.insertInstruction(insertPos+3, pop, body);
                AVM2Instruction jumpIns = code.code.get(insertPos+2);
                AVM2Instruction popIns = code.code.get(insertPos+3);
                AVM2Instruction afterPop = code.code.get(insertPos+4);
                long jumpEnd = jumpIns.getAddress() + 4;
                jumpIns.operands[0] = (int)(afterPop.getAddress() - jumpEnd);
                ABCException ex = new ABCException();
                ex.start = (int) code.code.get(insertPos).getAddress();
                ex.end = (int) code.code.get(insertPos+2).getAddress();
                ex.target = (int) popIns.getAddress();
                ex.type_index = 0; ex.name_index = 0;
                List<ABCException> exList = new ArrayList<ABCException>();
                if (body.exceptions != null) for (ABCException e : body.exceptions) exList.add(e);
                exList.add(ex); body.exceptions = exList.toArray(new ABCException[0]);
                if (body.max_stack < 2) body.max_stack = 2;
                body.max_scope_depth = Math.max(body.max_scope_depth, body.init_scope_depth+2);
                body.setCode(code); body.setModified();
                System.out.println("Hooked giveUpOnSteam -> tasInstallBridge"); found=true;
            }
        }
        if(!found) throw new RuntimeException("giveUpOnSteam not found");
        Object tag = swf.getAbcList().get(0);
        if (tag instanceof DoABC2Tag) ((DoABC2Tag)tag).setModified(true);
        else if (tag instanceof DoABCTag) ((DoABCTag)tag).setModified(true);
        try (FileOutputStream fos=new FileOutputStream(outPath)) { swf.saveTo(fos); }
        System.out.println("Saved "+outPath);
    }
}
