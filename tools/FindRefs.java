import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import com.jpexs.decompiler.flash.abc.avm2.instructions.*;
import java.io.*;
import java.util.*;
public class FindRefs {
  static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return ns+"::"+n; }catch(Exception e){return "?";} }
  public static void main(String[] a)throws Exception{
    SWF swf; try(FileInputStream f=new FileInputStream(a[0])){swf=new SWF(f,false);} 
    ABC abc=swf.getAbcList().get(0).getABC();
    String needle=a[1].toLowerCase();
    Set<Integer> mns=new HashSet<Integer>();
    for(int i=1;i<abc.constants.getMultinameCount();i++){
      String s=mn(abc,i).toLowerCase();
      if(s.contains(needle)) { mns.add(i); System.out.println("MN["+i+"]="+mn(abc,i)); }
    }
    for(int ci=0;ci<abc.class_info.size();ci++){
      ClassInfo c=abc.class_info.get(ci); InstanceInfo ii=abc.instance_info.get(ci);
      checkTraits(abc, c.static_traits.traits, "class"+ci+" static", mns);
      checkTraits(abc, ii.instance_traits.traits, "class"+ci+" inst", mns);
    }
    for(int si=0;si<abc.script_info.size();si++){
      checkTraits(abc, abc.script_info.get(si).traits.traits, "script"+si, mns);
    }
  }
  static void checkTraits(ABC abc, List<Trait> traits, String ctx, Set<Integer> mns)throws Exception{
    for(Trait t: traits){
      if(t instanceof TraitMethodGetterSetter){
        TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t;
        MethodBody b=abc.findBody(tm.method_info);
        if(b==null) continue;
        try{
          String name=mn(abc, t.name_index);
          for(AVM2Instruction ins: b.getCode().code){
            if(ins.operands!=null && ins.operands.length>0){
              String nm=ins.definition.instructionName;
              if(nm.contains("prop")||nm.equals("getlex")||nm.equals("findpropstrict")||nm.equals("findproperty")||nm.equals("finddef")||nm.equals("coerce")||nm.equals("astype")||nm.equals("istype")||nm.equals("getsuper")||nm.equals("setsuper")||nm.equals("callsuper")||nm.equals("callsupervoid")||nm.equals("constructsuper")||nm.equals("newclass")||nm.equals("newfunction")||nm.equals("callproplex")||nm.equals("applytype")){
                if(mns.contains(ins.operands[0])) {
                  System.out.println("HIT in "+ctx+" trait="+name+" ins="+nm+" mn="+mn(abc,ins.operands[0]));
                }
              }
            }
          }
        }catch(Exception e){}
      }
    }
  }
}
