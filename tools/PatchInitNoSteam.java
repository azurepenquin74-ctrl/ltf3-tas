import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.*;
import java.util.*;

public class PatchInitNoSteam {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return (ns.isEmpty()?"":ns+"::")+n; }catch(Exception e){return "?";} }
    static int findQName(ABC abc, String ns, String name){
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            if(m.kind!=Multiname.QNAME && m.kind!=Multiname.QNAMEA) continue;
            try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):"";
                if(!name.equals(n)) continue;
                String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);} 
                if(ns.equals(nsn)) return i;
            }catch(Exception e){}
        }
        return -1;
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        // find giveUpOnSteam multiname (any ns containing giveUpOnSteam name)
        int giveUpMn = -1;
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):"";
                if("giveUpOnSteam".equals(n)) { giveUpMn=i; break; }
            }catch(Exception e){}
        }
        if(giveUpMn<0) throw new RuntimeException("giveUpOnSteam multiname not found");
        System.out.println("giveUpOnSteam mn="+giveUpMn);

        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            String cname = mn(abc, ii.name_index);
            if(!cname.toLowerCase().contains("ltf3fresteamworks")) continue;
            ClassInfo cinfo=abc.class_info.get(ci);
            for(Trait t: cinfo.static_traits.traits){
                String n=mn(abc,t.name_index);
                if(!"init".equals(n)) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t;
                MethodBody body=abc.findBody(tm.method_info);
                MethodInfo mi=abc.method_info.get(tm.method_info);
                if(body==null||mi==null) continue;
                AVM2Code code = new AVM2Code();
                code.code = new ArrayList<AVM2Instruction>();
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.FindPropertyStrict, new int[]{giveUpMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{giveUpMn, 0}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));
                body.max_stack = 2;
                body.max_regs = Math.max(body.max_regs, 2);
                body.max_scope_depth = Math.max(body.max_scope_depth, body.init_scope_depth+1);
                body.exceptions = new ABCException[0];
                mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION;
                mi.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS;
                mi.flags &= ~MethodInfo.FLAG_NEED_REST;
                body.setCode(code);
                body.setModified();
                System.out.println("Patched init on "+cname);
                found=true;
            }
        }
        if(!found) throw new RuntimeException("init not found");
        Object tag = swf.getAbcList().get(0);
        if (tag instanceof com.jpexs.decompiler.flash.tags.DoABC2Tag) ((com.jpexs.decompiler.flash.tags.DoABC2Tag)tag).setModified(true);
        else if (tag instanceof com.jpexs.decompiler.flash.tags.DoABCTag) ((com.jpexs.decompiler.flash.tags.DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}

