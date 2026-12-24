import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import com.jpexs.decompiler.flash.abc.types.*; import com.jpexs.decompiler.flash.abc.types.traits.*; import java.io.*; import java.util.*;
public class ListTraits {
 static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
 static String qn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return ns+":"+n; }catch(Exception e){return "?";} }
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} ABC abc=swf.getAbcList().get(0).getABC(); String needle=a[1].toLowerCase();
  for(int ci=0;ci<abc.class_info.size();ci++){ InstanceInfo ii=abc.instance_info.get(ci); String cn=qn(abc,ii.name_index); if(!cn.toLowerCase().contains(needle)) continue;
   System.out.println("CLASS "+cn);
   print(abc, abc.class_info.get(ci).static_traits.traits, "static");
   print(abc, ii.instance_traits.traits, "inst");
  }
 }
 static void print(ABC abc, List<Trait> traits, String kind) throws Exception{
  for(Trait t: traits){ String n=mn(abc,t.name_index); String info=kind+" "+n+" kind="+t.kindType;
   if(t instanceof TraitMethodGetterSetter){ TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info); if(body!=null){ info+=" code="+body.getCode().code.size()+" mi="+tm.method_info; } }
   System.out.println("  "+info);
  }
 }
}
