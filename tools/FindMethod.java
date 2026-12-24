import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.ScriptPack;
import com.jpexs.decompiler.flash.abc.types.Multiname;
import com.jpexs.decompiler.flash.abc.types.traits.Trait;
import com.jpexs.decompiler.flash.abc.types.traits.TraitClass;
import com.jpexs.decompiler.flash.abc.types.ClassInfo;
import com.jpexs.decompiler.flash.abc.types.InstanceInfo;
import java.io.FileInputStream;
import java.lang.reflect.Field;
import java.util.Arrays;

public class FindMethod {
    static String traitName(ABC abc, Trait t) {
        try {
            Multiname m = abc.constants.getMultiname(t.name_index);
            int si = m.name_index;
            if (si <= 0 || si >= abc.constants.getStringCount()) return "";
            return abc.constants.getString(si);
        } catch (Exception e) { return ""; }
    }
    public static void main(String[] args) throws Exception {
        String swfPath = args[0];
        String needle = args.length > 1 ? args[1] : "enterFrameTick";
        SWF swf;
        try (FileInputStream fis = new FileInputStream(swfPath)) { swf = new SWF(fis, false); }
        ABC abc = swf.getAbcList().get(0).getABC();
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))) {
            Trait t = sp.getPublicTrait();
            if (!(t instanceof TraitClass)) continue;
            TraitClass tc = (TraitClass) t;
            ClassInfo ci = abc.class_info.get(tc.class_info);
            InstanceInfo ii = abc.instance_info.get(tc.class_info);
            for (Trait tr : ii.instance_traits.traits) {
                String n = traitName(abc, tr);
                if (n.toLowerCase().contains(needle.toLowerCase())) {
                    String extra = "";
                    try { Field f = tr.getClass().getField("method_info"); extra = " method_info=" + f.getInt(tr); } catch (Exception e) {}
                    System.out.println("INSTANCE " + n + " kind=" + tr.kindType + " class=" + tr.getClass().getName() + extra);
                }
            }
            for (Trait tr : ci.static_traits.traits) {
                String n = traitName(abc, tr);
                if (n.toLowerCase().contains(needle.toLowerCase())) {
                    String extra = "";
                    try { Field f = tr.getClass().getField("method_info"); extra = " method_info=" + f.getInt(tr); } catch (Exception e) {}
                    System.out.println("STATIC " + n + " kind=" + tr.kindType + " class=" + tr.getClass().getName() + extra);
                }
            }
        }
    }
}
