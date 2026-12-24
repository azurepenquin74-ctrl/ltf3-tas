import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.types.*;
import java.io.*;
public class FindMn {
  public static void main(String[] a)throws Exception{
    SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} 
    ABC abc=swf.getAbcList().get(0).getABC();
    String needle=a.length>1?a[1]:"";
    for(int i=1;i<abc.constants.getMultinameCount();i++){
      Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
      try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):"";
        String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);}
        if(n.toLowerCase().contains(needle.toLowerCase())) System.out.println(i+" kind="+m.kind+" ns="+ns+" name="+n);
      }catch(Exception e){}
    }
  }
}
