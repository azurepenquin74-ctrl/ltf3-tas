import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.*; import java.util.*;
public class DebugAddrs {
  static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
  public static void main(String[] a)throws Exception{
    SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} 
    ABC abc=swf.getAbcList().get(0).getABC();
    for(int ci=0;ci<abc.class_info.size();ci++){
      InstanceInfo ii=abc.instance_info.get(ci);
      List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
      for(Trait t: lists){
        String n=mn(abc,t.name_index);
        if(!"onEachSecond".equals(n)) continue;
        if(!(t instanceof TraitMethodGetterSetter)) continue;
        MethodBody body=abc.findBody(((TraitMethodGetterSetter)t).method_info);
        AVM2Code c2=body.getCode();
        for(int i=0;i<c2.code.size();i++){
          System.out.println(i+" addr="+c2.code.get(i).getAddress()+" len="+c2.code.get(i).getBytesLength()+" op="+c2.code.get(i).definition.instructionName+" args="+java.util.Arrays.toString(c2.code.get(i).operands));
        }
        System.out.println("exc count="+(body.exceptions==null?0:body.exceptions.length));
        if(body.exceptions!=null) for(ABCException ex: body.exceptions) System.out.println(" exc start="+ex.start+" end="+ex.end+" target="+ex.target);
      }
    }
  }
}
