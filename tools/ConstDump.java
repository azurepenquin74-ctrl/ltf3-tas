import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import com.jpexs.decompiler.flash.abc.types.*; import com.jpexs.decompiler.flash.abc.types.traits.*; import java.io.*; import java.util.*;
public class ConstDump {
 static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; return (si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; }catch(Exception e){return "?";} }
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} ABC abc=swf.getAbcList().get(0).getABC();
  String needle=a[1];
  for(int ci=0;ci<abc.class_info.size();ci++){
   List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(abc.instance_info.get(ci).instance_traits.traits);
   for(Trait t: lists){ String n=mn(abc,t.name_index); if(!n.contains(needle)) continue; if(t instanceof TraitSlotConst){ TraitSlotConst c=(TraitSlotConst)t; String extra=""; try{ if(c.value_kind==3) extra=" int="+abc.constants.getInt(c.value_index); else if(c.value_kind==4) extra=" uint="+abc.constants.getUInt(c.value_index); else if(c.value_kind==6) extra=" double="+abc.constants.getDouble(c.value_index); else if(c.value_kind==1) extra=" str="+abc.constants.getString(c.value_index); }catch(Exception ex){ extra=" err"; } System.out.println(n+" kind="+c.value_kind+" idx="+c.value_index+extra); } }
  }
 }
}
