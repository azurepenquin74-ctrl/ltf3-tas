import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.types.Multiname;
import com.jpexs.decompiler.flash.abc.types.Namespace;
import java.io.FileInputStream;

public class DumpOne {
    public static void main(String[] args) throws Exception {
        SWF swf;
        try (FileInputStream fis = new FileInputStream(args[0])) { swf = new SWF(fis, false); }
        ABC abc = swf.getAbcList().get(0).getABC();
        int idx = Integer.parseInt(args[1]);
        Multiname m = abc.constants.getMultiname(idx);
        System.out.println("kind=" + m.kind + " name_index=" + m.name_index + " namespace_index=" + m.namespace_index + " qname_index=" + m.qname_index);
        if (m.name_index > 0 && m.name_index < abc.constants.getStringCount()) {
            System.out.println("name=" + abc.constants.getString(m.name_index));
        }
        if (m.namespace_index > 0) {
            Namespace ns = abc.constants.getNamespace(m.namespace_index);
            System.out.println("ns.kind=" + ns.kind + " ns.name_index=" + ns.name_index);
            if (ns.name_index > 0) System.out.println("ns.name=" + abc.constants.getString(ns.name_index));
        }
        System.out.println("stringCount=" + abc.constants.getStringCount());
        System.out.println("multinameCount=" + abc.constants.getMultinameCount());
    }
}
