import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.ScriptPack;
import com.jpexs.decompiler.flash.abc.types.Multiname;
import com.jpexs.decompiler.flash.abc.types.traits.Trait;
import com.jpexs.decompiler.flash.abc.types.traits.TraitClass;
import com.jpexs.decompiler.flash.abc.types.traits.TraitMethodGetterSetter;
import com.jpexs.decompiler.flash.abc.types.traits.TraitSlotConst;
import com.jpexs.decompiler.flash.abc.types.ClassInfo;
import java.io.FileInputStream;
import java.util.Arrays;

public class DumpTraits {
    static String traitName(ABC abc, Trait t) {
        try {
            Multiname m = abc.constants.getMultiname(t.name_index);
            int si = m.name_index;
            if (si <= 0 || si >= abc.constants.getStringCount()) return "<bad si=" + si + " ni=" + t.name_index + ">";
            return abc.constants.getString(si);
        } catch (Exception e) { return "<err:" + e + ">"; }
    }
    public static void main(String[] args) throws Exception {
        SWF swf;
        try (FileInputStream fis = new FileInputStream(args[0])) { swf = new SWF(fis, false); }
        ABC abc = swf.getAbcList().get(0).getABC();
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))) {
            Trait t = sp.getPublicTrait();
            if (!(t instanceof TraitClass)) continue;
            TraitClass tc = (TraitClass) t;
            ClassInfo ci = abc.class_info.get(tc.class_info);
            int n = 0;
            int shown = 0;
            for (Trait tr : ci.static_traits.traits) {
                String name = traitName(abc, tr);
                boolean tas = name.startsWith("tas") || name.startsWith("TAS_") || name.contains("onTick") || name.startsWith("<bad") || name.startsWith("<err");
                if (tas && shown < 10) {
                    String extra = "";
                    if (tr instanceof TraitMethodGetterSetter) {
                        TraitMethodGetterSetter tm = (TraitMethodGetterSetter) tr;
                        extra = " method_info=" + tm.method_info + " body=" + (abc.findBody(tm.method_info) != null);
                    } else if (tr instanceof TraitSlotConst) {
                        TraitSlotConst ts = (TraitSlotConst) tr;
                        extra = " type_index=" + ts.type_index + " value_index=" + ts.value_index + " vkind=" + ts.value_kind;
                    }
                    System.out.println("STATIC " + name + " ni=" + tr.name_index + " kind=" + tr.kindType + extra);
                    shown++;
                }
                n++;
            }
            System.out.println("TOTAL STATIC=" + n);
        }
    }
}
