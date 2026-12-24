import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import java.io.*;
public class FindStr2 {
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream f=new FileInputStream(a[0])){swf=new SWF(f,false);} 
  ABC abc=swf.getAbcList().get(0).getABC();
  for(int i=1;i<abc.constants.getStringCount();i++){ String s=abc.constants.getString(i); if("call".equals(s)||"available".equals(s)||"addCallback".equals(s)) System.out.println(i+" : "+s); }
 }
}
