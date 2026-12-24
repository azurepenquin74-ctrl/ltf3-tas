import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import com.jpexs.decompiler.flash.abc.types.*; import java.io.*;
public class FindMultiByStr {
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream f=new FileInputStream(a[0])){swf=new SWF(f,false);} 
  ABC abc=swf.getAbcList().get(0).getABC();
  int si=Integer.parseInt(a[1]);
  for(int i=1;i<abc.constants.getMultinameCount();i++){
   Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
   if(m.name_index==si){
    String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);}
    System.out.println(i+" kind="+m.kind+" ns="+ns+" nameIdx="+si+" nsset="+m.namespace_set_index);
   }
  }
 }
}
