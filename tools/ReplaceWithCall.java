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

public class ReplaceWithCall {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static int findQName(ABC abc, String name){
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            if(m.kind!=Multiname.QNAME && m.kind!=Multiname.QNAMEA) continue;
            try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):"";
                if(name.equals(n)) return i; }catch(Exception e){}
        }
        return -1;
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1], classNeedle=args[2], methodName=args[3], targetName=args[4];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        int mainMn = -1; int targetMn = findQName(abc, targetName);
        // find Main multiname
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            if(m.kind!=Multiname.QNAME && m.kind!=Multiname.QNAMEA) continue;
            try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} if("Main".equals(n) && "src".equals(ns)) { mainMn=i; break; } }catch(Exception e){}
        }
        if(targetMn<0) throw new RuntimeException("target not found: "+targetName);
        if(mainMn<0) throw new RuntimeException("Main not found");
        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            String cname = mn(abc, ii.name_index);
            if(!cname.toLowerCase().contains(classNeedle.toLowerCase())) continue;
            List<Trait> lists = new ArrayList<Trait>();
            lists.addAll(abc.class_info.get(ci).static_traits.traits);
            lists.addAll(ii.instance_traits.traits);
            for(Trait t: lists){
                String n=mn(abc,t.name_index);
                if(!methodName.equals(n)) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t;
                MethodBody body=abc.findBody(tm.method_info);
                MethodInfo mi=abc.method_info.get(tm.method_info);
                if(body==null||mi==null) continue;
                AVM2Code code = new AVM2Code();
                code.code = new ArrayList<AVM2Instruction>();
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{targetMn, 0}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));
                body.max_stack = 2; body.max_regs = Math.max(body.max_regs, 1);
                body.max_scope_depth = Math.max(body.max_scope_depth, body.init_scope_depth+1);
                body.exceptions = new ABCException[0];
                mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION;
                mi.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS;
                mi.flags &= ~MethodInfo.FLAG_NEED_REST;
                body.setCode(code); body.setModified();
                System.out.println("Replaced "+cname+"."+n+" -> calls "+targetName);
                found=true;
            }
        }
        if(!found) throw new RuntimeException("not found: "+classNeedle+"."+methodName);
        Object tag=swf.getAbcList().get(0);
        if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
        else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}
