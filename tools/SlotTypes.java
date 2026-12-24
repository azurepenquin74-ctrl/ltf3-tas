import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import com.jpexs.decompiler.flash.abc.types.*; import com.jpexs.decompiler.flash.abc.types.traits.*; import java.io.*; import java.util.*;
public class SlotTypes {
 static String qn(ABC abc,int idx){ if(idx<=0) return "*"; try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return "?"; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return (ns.isEmpty()?"":ns+"::")+n; }catch(Exception e){return "?";} }
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} ABC abc=swf.getAbcList().get(0).getABC();
  Set<String> want=new HashSet<String>(Arrays.asList(a[1].split(",")));
  for(int ci=0;ci<abc.instance_info.size();ci++){ InstanceInfo ii=abc.instance_info.get(ci); String cn=qn(abc,ii.name_index); if(!cn.equals("src.system::ProfileState")) continue;
   for(Trait t: ii.instance_traits.traits){ String n=qn(abc,t.name_index); String sh=n.contains("::")?n.substring(n.lastIndexOf("::")+2):n; if(!want.contains(sh)) continue;
    String type="other"; if(t instanceof TraitSlotConst){ type=qn(abc,((TraitSlotConst)t).type_index); }
    System.out.println(sh+" : "+type);
   }
  }
 }
}
