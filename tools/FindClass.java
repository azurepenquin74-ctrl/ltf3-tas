import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import com.jpexs.decompiler.flash.abc.types.*; import java.io.*;
public class FindClass {
 static String qn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return ns+":"+n; }catch(Exception e){return "?";} }
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} ABC abc=swf.getAbcList().get(0).getABC(); String needle=a[1].toLowerCase();
  for(int ci=0;ci<abc.instance_info.size();ci++){ String n=qn(abc, abc.instance_info.get(ci).name_index); if(n.toLowerCase().contains(needle)) System.out.println(ci+" "+n); }
 }
}
