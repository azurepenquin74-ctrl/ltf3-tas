import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import com.jpexs.decompiler.flash.abc.avm2.AVM2Code; import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction; import com.jpexs.decompiler.flash.abc.types.*; import com.jpexs.decompiler.flash.abc.types.traits.*; import java.io.*; import java.util.*;
public class FindLex {
 static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return (ns.isEmpty()?"":ns+"::")+n; }catch(Exception e){return "?";} }
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} ABC abc=swf.getAbcList().get(0).getABC(); String needle=a[1].toLowerCase();
  for(int ci=0;ci<abc.class_info.size();ci++){
   InstanceInfo ii=abc.instance_info.get(ci); String cname=mn(abc,ii.name_index);
   List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
   for(Trait t: lists){ if(!(t instanceof TraitMethodGetterSetter)) continue; TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info); if(body==null) continue;
    AVM2Code code=body.getCode();
    for(int i=0;i<code.code.size();i++){ AVM2Instruction ins=code.code.get(i); String nm=ins.definition.instructionName; if((nm.equals("getlex")||nm.equals("findpropstrict")||nm.equals("getproperty")||nm.equals("callproperty")||nm.equals("callpropvoid")) && ins.operands!=null && ins.operands.length>0){ String n=mn(abc, ins.operands[0]).toLowerCase(); if(n.contains(needle)) System.out.println(cname+" :: "+mn(abc,t.name_index)+" @"+i+" "+nm+" "+mn(abc,ins.operands[0])); } }
   }
  }
 }
}
