import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction; import com.jpexs.decompiler.flash.abc.types.*; import com.jpexs.decompiler.flash.abc.types.traits.*; import java.io.*; import java.util.*;
public class DumpNativeNape {
 static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return (ns.isEmpty()?"":ns+"::")+n; }catch(Exception e){return "?";} }
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} ABC abc=swf.getAbcList().get(1).getABC();
  for(int ci=0;ci<abc.class_info.size();ci++){
   InstanceInfo ii=abc.instance_info.get(ci); String cname=mn(abc,ii.name_index); if(!cname.toLowerCase().contains("nativenape")) continue;
   System.out.println("CLASS "+cname);
   dump(abc, abc.class_info.get(ci).static_traits.traits, "static");
   dump(abc, ii.instance_traits.traits, "instance");
  }
 }
 static void dump(ABC abc, List<Trait> traits, String kind) throws Exception{
  for(Trait t: traits){ String n=mn(abc,t.name_index); System.out.println(" TRAIT "+kind+" "+n+" kind="+t.kindType);
   if(!(t instanceof TraitMethodGetterSetter)) continue; TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info); MethodInfo mi=abc.method_info.get(tm.method_info);
   if(body==null){ System.out.println("  no body"); continue; }
   System.out.println("  max_stack="+body.max_stack+" max_regs="+body.max_regs+" init="+body.init_scope_depth+" max="+body.max_scope_depth+" code="+body.getCode().code.size());
   System.out.println("  mi="+tm.method_info+" ret="+mn(abc,mi.ret_type)+" params="+mi.param_types.length);
   for(int i=0;i<Math.min(200, body.getCode().code.size()); i++){ AVM2Instruction ins=body.getCode().code.get(i); StringBuilder sb=new StringBuilder(); sb.append("    ").append(i).append(": ").append(ins.definition.instructionName); if(ins.operands!=null) for(int op:ins.operands) sb.append(" ").append(op); System.out.println(sb.toString()); }
  }
 }
}
