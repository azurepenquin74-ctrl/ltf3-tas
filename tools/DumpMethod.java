import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.ScriptPack;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.*;
import java.util.*;

public class DumpMethod {
    static String traitName(ABC abc, Trait t) {
        try { Multiname m = abc.constants.getMultiname(t.name_index); int si=m.name_index; if(si<=0||si>=abc.constants.getStringCount()) return ""; return abc.constants.getString(si); } catch(Exception e){return "";}
    }
    public static void main(String[] args) throws Exception {
        String swfPath=args[0]; String needle=args[1]; int max= args.length>2?Integer.parseInt(args[2]):60;
        SWF swf; try(FileInputStream fis=new FileInputStream(swfPath)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))) {
            Trait t=sp.getPublicTrait(); if(!(t instanceof TraitClass)) continue; TraitClass tc=(TraitClass)t;
            ClassInfo ci=abc.class_info.get(tc.class_info); InstanceInfo ii=abc.instance_info.get(tc.class_info);
            List<Trait> all=new ArrayList<Trait>(); for(Trait tr:ci.static_traits.traits) all.add(tr); for(Trait tr:ii.instance_traits.traits) all.add(tr);
            for (Trait tr: all) {
                String n=traitName(abc,tr);
                if(!n.equalsIgnoreCase(needle)) continue;
                System.out.println("FOUND "+n+" kind="+tr.kindType);
                if(!(tr instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)tr;
                MethodBody body=abc.findBody(tm.method_info);
                if(body==null){ System.out.println("no body"); continue; }
                System.out.println("max_stack="+body.max_stack+" max_regs="+body.max_regs+" init_scope="+body.init_scope_depth+" max_scope="+body.max_scope_depth+" code="+body.getCode().code.size());
                for(int i=0;i<Math.min(max, body.getCode().code.size()); i++){
                    AVM2Instruction ins = body.getCode().code.get(i);
                    StringBuilder sb=new StringBuilder();
                    sb.append(i).append(": ").append(ins.definition.instructionName);
                    if(ins.operands!=null) for(int o:ins.operands) sb.append(" ").append(o);
                    System.out.println(sb.toString());
                }
            }
        }
    }
}
