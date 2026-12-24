import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import java.io.*;
public class Counts {
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream f=new FileInputStream(a[0])){swf=new SWF(f,false);} 
  ABC abc=swf.getAbcList().get(0).getABC();
  System.out.println("scripts="+abc.script_info.size()+" classes="+abc.class_info.size()+" instances="+abc.instance_info.size()+" bodies="+abc.bodies.size()+" methods="+abc.method_info.size());
 }
}
