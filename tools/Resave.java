import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.tags.DoABC2Tag;
import com.jpexs.decompiler.flash.tags.DoABCTag;
import java.io.*;
public class Resave {
  public static void main(String[] a)throws Exception{
    SWF swf; try(FileInputStream f=new FileInputStream(a[0])){swf=new SWF(f,false);} 
    Object tag=swf.getAbcList().get(0);
    if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
    else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
    try(FileOutputStream fo=new FileOutputStream(a[1])){swf.saveTo(fo);} 
    System.out.println("ok");
  }
}
