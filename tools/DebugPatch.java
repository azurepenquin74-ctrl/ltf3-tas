import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.*;
import java.util.*;

public class DebugPatch {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return (ns.isEmpty()?"":ns+"::")+n; }catch(Exception e){return "?";} }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        int giveUpMn = -1;
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):"";
                if("giveUpOnSteam".equals(n)) { giveUpMn=i; break; }
            }catch(Exception e){}
        }
        System.out.println("giveUpMn="+giveUpMn);
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            String cname = mn(abc, ii.name_index);
            if(!cname.toLowerCase().contains("ltf3fresteamworks")) continue;
            ClassInfo cinfo=abc.class_info.get(ci);
            for(Trait t: cinfo.static_traits.traits){
                String n=mn(abc,t.name_index);
                if(!"init".equals(n)) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t;
                MethodBody body=abc.findBody(tm.method_info);
                System.out.println("found init body="+(body!=null));
                if(body==null) continue;
                byte[] before = body.getCodeBytes();
                System.out.println("before bytes len="+(before==null?-1:before.length));
                AVM2Code old = body.getCode();
                System.out.println("old ins count="+old.code.size());
                AVM2Code code = new AVM2Code();
                code.code = new ArrayList<AVM2Instruction>();
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.FindPropertyStrict, new int[]{giveUpMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{giveUpMn, 0}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));
                body.max_stack = 2;
                body.max_scope_depth = Math.max(body.max_scope_depth, body.init_scope_depth+1);
                body.exceptions = new ABCException[0];
                body.setCode(code);
                byte[] newBytes = code.getBytes();
                System.out.println("new bytes len="+(newBytes==null?-1:newBytes.length));
                body.setCodeBytes(newBytes);
                body.setModified();
                System.out.println("abc modified="+abc.isModified());
            }
        }
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("saved");
    }
}
