import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import java.io.*;
public class AbcVer {
  public static void main(String[] a) throws Exception {
    SWF swf;
    try (FileInputStream f = new FileInputStream(a[0])) { swf = new SWF(f, false); }
    ABC abc = swf.getAbcList().get(0).getABC();
    System.out.println("major=" + abc.version.major + " minor=" + abc.version.minor);
    System.out.println("float=" + abc.constants.getFloatCount() + " float4=" + abc.constants.getFloat4Count() + " dec=" + abc.constants.getDecimalCount());
  }
}

