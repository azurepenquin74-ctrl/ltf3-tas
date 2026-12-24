import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import com.jpexs.decompiler.flash.abc.types.*; import com.jpexs.decompiler.flash.abc.types.traits.*; import java.io.*; import java.util.*;
public class DumpInitBytes {
 static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; return (si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; }catch(Exception e){return "?";} }
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} ABC abc=swf.getAbcList().get(0).getABC();
  for(int ci=0;ci<abc.class_info.size();ci++){ InstanceInfo ii=abc.instance_info.get(ci); List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
   for(Trait t: lists){ if(!"initProfileState".equals(mn(abc,t.name_index))||!(t instanceof TraitMethodGetterSetter)) continue;
    MethodBody body=abc.findBody(((TraitMethodGetterSetter)t).method_info); byte[] b=body.getCodeBytes();
    System.out.println("len="+b.length+" codeInsns="+body.getCode().code.size());
    StringBuilder sb=new StringBuilder(); for(int i=0;i<Math.min(24,b.length);i++) sb.append(String.format("%02X ",b[i])); System.out.println(sb);
    System.out.println("exc="+(body.exceptions==null?0:body.exceptions.length)+" maxStack="+body.max_stack+" maxRegs="+body.max_regs);
   }
  }
 }
}
