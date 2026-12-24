import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.*; import java.util.*;
public class FindTraitClass {
  static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
  static String qn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return ns+":"+n; }catch(Exception e){return "?";} }
  public static void main(String[] a)throws Exception{
    SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} 
    ABC abc=swf.getAbcList().get(0).getABC();
    String needle=a[1];
    for(int ci=0;ci<abc.class_info.size();ci++){
      InstanceInfo ii=abc.instance_info.get(ci);
      String cn=qn(abc, ii.name_index);
      List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
      for(Trait t: lists){
        String n=mn(abc,t.name_index);
        if(n.equals(needle)){
          String kind="other";
          if(t instanceof TraitMethodGetterSetter){ TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info); kind="mi="+tm.method_info+" hasBody="+(body!=null); if(body!=null) kind+=" code="+body.getCode().code.size()+" maxRegs="+body.max_regs+" stack="+body.max_stack+" scope="+body.init_scope_depth+"-"+body.max_scope_depth; }
          System.out.println((t.kindType==Trait.TRAIT_METHOD?"inst ":"other ")+cn+" :: "+n+"  "+kind);
        }
      }
    }
  }
}
