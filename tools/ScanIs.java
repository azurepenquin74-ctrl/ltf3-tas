import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.abc.ABC; import com.jpexs.decompiler.flash.abc.avm2.AVM2Code; import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction; import com.jpexs.decompiler.flash.abc.types.*; import com.jpexs.decompiler.flash.abc.types.traits.*; import java.io.*; import java.util.*;
public class ScanIs {
 static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return ns+"::"+n; }catch(Exception e){return "?";} }
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);} ABC abc=swf.getAbcList().get(0).getABC();
  int want=Integer.parseInt(a[1]);
  System.out.println("want mult "+want+" = "+mn(abc,want));
  for(MethodBody body: abc.bodies){
   AVM2Code c; try{ c=body.getCode(); }catch(Exception e){ continue; }
   if(c==null||c.code==null) continue;
   for(int i=0;i<c.code.size();i++){
    AVM2Instruction ins=c.code.get(i);
    if(ins.operands==null) continue;
    boolean has=false; for(int op: ins.operands) if(op==want) has=true;
    if(!has) continue;
    System.out.println("mi="+body.method_info+" idx="+i+" "+ins.definition.instructionName+" ops="+Arrays.toString(ins.operands));
   }
  }
 }
}
