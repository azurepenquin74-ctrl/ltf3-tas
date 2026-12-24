import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import java.io.FileInputStream;
public class T2 { public static void main(String[]a)throws Exception{ SWF s; try(FileInputStream f=new FileInputStream(a[0])){s=new SWF(f,false);} ABC abc=s.getAbcList().get(0).getABC();
System.out.println("methods="+abc.method_info.size()+" bodies="+abc.bodies.size()+" classes="+abc.class_info.size()+" instances="+abc.instance_info.size()+" scripts="+abc.script_info.size()+" metadata="+abc.metadata_info.size()); }}
