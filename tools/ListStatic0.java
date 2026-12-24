import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import com.jpexs.decompiler.flash.abc.ScriptPack; import com.jpexs.decompiler.flash.abc.types.*; import com.jpexs.decompiler.flash.abc.types.traits.*; import java.io.*; import java.util.*;
public class ListStatic0 {
 static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream f=new FileInputStream(a[0])){swf=new SWF(f,false);} ABC abc=swf.getAbcList().get(0).getABC();
  TraitClass main=null; for(ScriptPack sp: swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))){ Trait t=sp.getPublicTrait(); if(t instanceof TraitClass){main=(TraitClass)t; break;}}
  for(Trait t: abc.class_info.get(main.class_info).static_traits.traits){
   if(!(t instanceof TraitMethodGetterSetter)) continue;
   TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t;
   MethodInfo mi=abc.method_info.get(tm.method_info);
   if(mi.param_types.length!=0) continue;
   String n=mn(abc,t.name_index);
   System.out.println(n+" ret="+mi.ret_type+" mid="+tm.method_info);
  }
 }
}
