import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import java.io.*;
public class CheckAbc {
  public static void main(String[] a)throws Exception{
    SWF swf; try(FileInputStream f=new FileInputStream(a[0])){swf=new SWF(f,false);} 
    ABC abc=swf.getAbcList().get(0).getABC();
    System.out.println("methods="+abc.method_info.size()+" bodies="+abc.bodies.size()+" classes="+abc.class_info.size()+" scripts="+abc.script_info.size());
    // try decompiling all scripts to force parse
    int ok=0,err=0;
    for(int i=0;i<abc.script_info.size();i++){
      try { abc.script_info.get(i).getTraits(abc, abc.script_info.get(i).traits, /*convertData*/null, /*path*/""+i, /*scriptIndex*/i, /*classIndex*/-1, /*isStatic*/false); ok++; }
      catch(Throwable t){ err++; if(err<10) System.out.println("script err "+i+": "+t); }
    }
    System.out.println("scripts ok="+ok+" err="+err);
  }
}
