import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import com.jpexs.decompiler.flash.abc.types.*; import com.jpexs.decompiler.flash.abc.types.traits.*; import java.io.*; import java.util.*;
public class DebugBodyBytes {
 static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} ABC abc=swf.getAbcList().get(0).getABC();
  for(int ci=0;ci<abc.class_info.size();ci++){ InstanceInfo ii=abc.instance_info.get(ci); List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
   for(Trait t: lists){ String n=mn(abc,t.name_index); if(!"onEachSecond".equals(n)||!(t instanceof TraitMethodGetterSetter)) continue; TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info); if(body==null) continue; byte[] b=body.getCodeBytes(); StringBuilder sb=new StringBuilder(); for(int i=0;i<Math.min(40,b.length);i++) sb.append(String.format("%02X ", b[i])); System.out.println(sb.toString()); }
  }
 }
}
