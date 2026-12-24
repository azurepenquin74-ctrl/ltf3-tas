import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.*;
import java.util.*;

public class DumpClassMethod {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return (ns.isEmpty()?"":ns+"::")+n; }catch(Exception e){return "?";} }
    public static void main(String[] args) throws Exception {
        String swfPath=args[0]; String classNeedle=args[1].toLowerCase(); String methodNeedle=args[2].toLowerCase(); int max=args.length>3?Integer.parseInt(args[3]):120;
        SWF swf; try(FileInputStream fis=new FileInputStream(swfPath)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            String cname = mn(abc, ii.name_index);
            if(!cname.toLowerCase().contains(classNeedle)) continue;
            System.out.println("CLASS["+ci+"] "+cname);
            ClassInfo cinfo=abc.class_info.get(ci);
            dumpTraits(abc, cinfo.static_traits.traits, "static", methodNeedle, max);
            dumpTraits(abc, ii.instance_traits.traits, "instance", methodNeedle, max);
        }
    }
    static void dumpTraits(ABC abc, List<Trait> traits, String kind, String methodNeedle, int max) throws Exception{
        for(Trait t: traits){
            String n=mn(abc,t.name_index);
            if(!n.toLowerCase().contains(methodNeedle)) continue;
            System.out.println("  TRAIT "+kind+" "+n+" kind="+t.kindType);
            if(!(t instanceof TraitMethodGetterSetter)) continue;
            TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t;
            MethodBody body=abc.findBody(tm.method_info);
            MethodInfo mi=abc.method_info.get(tm.method_info);
            if(body==null){ System.out.println("  no body"); continue; }
            System.out.println("  max_stack="+body.max_stack+" max_regs="+body.max_regs+" init_scope="+body.init_scope_depth+" max_scope="+body.max_scope_depth+" code="+body.getCode().code.size());
            System.out.println("  method_info="+tm.method_info+" ret="+mn(abc,mi.ret_type)+" params="+mi.param_types.length);
            for(int i=0;i<Math.min(max, body.getCode().code.size()); i++){
                AVM2Instruction ins = body.getCode().code.get(i);
                StringBuilder sb=new StringBuilder();
                sb.append("    ").append(i).append(": ").append(ins.definition.instructionName);
                if(ins.operands!=null) for(int o:ins.operands) sb.append(" ").append(o);
                System.out.println(sb.toString());
            }
        }
    }
}
