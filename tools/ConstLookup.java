import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import java.io.FileInputStream;

public class ConstLookup {
    public static void main(String[] args) throws Exception {
        SWF swf; try (FileInputStream fis = new FileInputStream(args[0])) { swf = new SWF(fis, false); }
        ABC abc = swf.getAbcList().get(0).getABC();
        String kind = args[1];
        int idx = Integer.parseInt(args[2]);
        if ("int".equals(kind)) System.out.println("int["+idx+"]="+abc.constants.getInt(idx));
        else if ("uint".equals(kind)) System.out.println("uint["+idx+"]="+abc.constants.getUInt(idx));
        else if ("double".equals(kind)) System.out.println("double["+idx+"]="+abc.constants.getDouble(idx));
        else if ("string".equals(kind)) System.out.println("string["+idx+"]="+abc.constants.getString(idx));
        else if ("ns".equals(kind)) System.out.println("ns["+idx+"] kind="+abc.constants.getNamespace(idx).kind+" name="+abc.constants.getNamespace(idx).name_index);
        else System.out.println("unknown kind");
    }
}
