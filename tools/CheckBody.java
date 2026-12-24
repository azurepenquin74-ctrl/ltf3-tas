import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.ScriptPack;
import com.jpexs.decompiler.flash.abc.types.Multiname;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import com.jpexs.decompiler.flash.abc.types.*;
import java.io.FileInputStream;
import java.util.Arrays;

public class CheckBody {
    static String traitName(ABC abc, Trait t) {
        try { Multiname m = abc.constants.getMultiname(t.name_index); int si=m.name_index; if(si<=0||si>=abc.constants.getStringCount()) return "<bad>"; return abc.constants.getString(si); } catch(Exception e){return "<err>";}
    }
    public static void main(String[] args) throws Exception {
        SWF swf; try (FileInputStream fis = new FileInputStream(args[0])) { swf = new SWF(fis, false); }
        ABC abc = swf.getAbcList().get(0).getABC();
        int mi = Integer.parseInt(args[1]);
        System.out.println("method_info count=" + abc.method_info.size()+" int="+abc.constants.getIntCount()+" uint="+abc.constants.getUIntCount()+" double="+abc.constants.getDoubleCount()+" str="+abc.constants.getStringCount()+" ns="+abc.constants.getNamespaceCount()+" nsset="+abc.constants.getNamespaceSetCount()+" multi="+abc.constants.getMultinameCount());
        MethodBody body = abc.findBody(mi);
        System.out.println("findBody("+mi+")=" + (body!=null));
        if (body != null) {
            System.out.println("codeSize=" + body.getCode().code.size() + " maxStack=" + body.max_stack + " localCount=" + body.max_regs);
            // print first 5 instructions
            for (int i=0;i<Math.min(8, body.getCode().code.size());i++) System.out.println("  "+body.getCode().code.get(i).definition.instructionName);
        }
        // also show trait named tasOnTick
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))) {
            Trait t = sp.getPublicTrait(); if (!(t instanceof TraitClass)) continue; TraitClass tc=(TraitClass)t; ClassInfo ci=abc.class_info.get(tc.class_info);
            for (Trait tr: ci.static_traits.traits) {
                String n=traitName(abc,tr); if("tasOnTick".equals(n) && tr instanceof TraitMethodGetterSetter){
                    TraitMethodGetterSetter tm=(TraitMethodGetterSetter)tr;
                    System.out.println("tasOnTick method_info="+tm.method_info);
                    MethodBody b2=abc.findBody(tm.method_info);
                    System.out.println("body="+(b2!=null));
                    if(b2!=null){ System.out.println("codeSize="+b2.getCode().code.size()); for(int i=0;i<Math.min(8,b2.getCode().code.size());i++) System.out.println("  "+b2.getCode().code.get(i).definition.instructionName); }
                }
            }
        }
    }
}
