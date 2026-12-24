import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import com.jpexs.decompiler.flash.abc.types.*; import com.jpexs.decompiler.flash.abc.types.traits.*; import java.io.*; import java.util.*;
public class MiName {
 static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return ns+"::"+n; }catch(Exception e){return "?";} }
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} ABC abc=swf.getAbcList().get(0).getABC();
  Set<Integer> want=new HashSet<Integer>(); for(int i=1;i<a.length;i++) want.add(Integer.parseInt(a[i]));
  for(int ci=0;ci<abc.class_info.size();ci++){ InstanceInfo ii=abc.instance_info.get(ci); String cn=mn(abc,ii.name_index);
   List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
   for(Trait t: lists){ if(t instanceof TraitMethodGetterSetter){ int mi=((TraitMethodGetterSetter)t).method_info; if(want.contains(mi)) System.out.println(mi+" "+cn+" :: "+mn(abc,t.name_index)); } }
  }
  // script init methods
  for(int si=0;si<abc.script_info.size();si++){ for(Trait t: abc.script_info.get(si).traits.traits){ if(t instanceof TraitMethodGetterSetter){ int mi=((TraitMethodGetterSetter)t).method_info; if(want.contains(mi)) System.out.println(mi+" script"+si+" :: "+mn(abc,t.name_index)); } } }
 }
}
