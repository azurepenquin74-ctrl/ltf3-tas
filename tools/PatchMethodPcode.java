import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.parser.pcode.ASM3Parser;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.*;
import java.nio.file.*;
import java.util.*;

public class PatchMethodPcode {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return (ns.isEmpty()?"":ns+"::")+n; }catch(Exception e){return "?";} }
    public static void main(String[] args) throws Exception {
        if(args.length < 5){
            System.err.println("Usage: PatchMethodPcode <in.swf> <classNameContains> <methodName> <pcodeFile> <out.swf>");
            System.exit(2);
        }
        String in=args[0], classNeedle=args[1].toLowerCase(), method=args[2], pcodePath=args[3], out=args[4];
        String pcode = new String(Files.readAllBytes(Paths.get(pcodePath)), "UTF-8");
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            String cname = mn(abc, ii.name_index);
            if(!cname.toLowerCase().contains(classNeedle)) continue;
            ClassInfo cinfo=abc.class_info.get(ci);
            found |= patchTraits(abc, cinfo.static_traits.traits, method, pcode);
            found |= patchTraits(abc, ii.instance_traits.traits, method, pcode);
        }
        if(!found){ System.err.println("METHOD NOT FOUND"); System.exit(3); }
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
    static boolean patchTraits(ABC abc, List<Trait> traits, String method, String pcode) throws Exception {
        boolean found=false;
        for(Trait t: traits){
            String n=mn(abc,t.name_index);
            if(!(t instanceof TraitMethodGetterSetter)) continue;
            if(!n.equals(method)) continue;
            TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t;
            MethodBody body=abc.findBody(tm.method_info);
            MethodInfo mi=abc.method_info.get(tm.method_info);
            if(body==null||mi==null) throw new RuntimeException("no body/mi for "+n);
            AVM2Code code = ASM3Parser.parse(abc, new StringReader(pcode), t, body, mi);
            body.setCode(code);
            body.max_stack = Math.max(body.max_stack, 4);
            body.max_regs = Math.max(body.max_regs, 2);
            mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION;
            System.out.println("Patched "+n);
            found=true;
        }
        return found;
    }
}
