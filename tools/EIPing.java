import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.ScriptPack;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.*;
import java.util.*;

public class EIPing {
    static String traitName(ABC abc, Trait t) {
        try { Multiname m = abc.constants.getMultiname(t.name_index); int si=m.name_index; if(si<=0||si>=abc.constants.getStringCount()) return ""; return abc.constants.getString(si); } catch(Exception e){return "";}
    }
    static String nsName(ABC abc, Multiname m) {
        try { if (m.namespace_index > 0) { Namespace ns = abc.constants.getNamespace(m.namespace_index); if (ns.name_index > 0) return abc.constants.getString(ns.name_index); } } catch (Exception e) {}
        return "";
    }
    static int findQName(ABC abc, String ns, String name) {
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) {
            Multiname m = abc.constants.getMultiname(i);
            if (m == null) continue;
            if (m.kind != Multiname.QNAME && m.kind != Multiname.QNAMEA) continue;
            try { int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue; String nsn=nsName(abc,m); if(ns.equals(nsn)) return i; } catch(Exception e){}
        }
        return -1;
    }
    static int findMulti(ABC abc, String name) {
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) {
            Multiname m = abc.constants.getMultiname(i);
            if (m == null) continue;
            if (m.kind != Multiname.MULTINAME && m.kind != Multiname.MULTINAMEA) continue;
            try { int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(name.equals(n)) return i; } catch(Exception e){}
        }
        return -1;
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        TraitClass main=null;
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))) { Trait t=sp.getPublicTrait(); if(t instanceof TraitClass){ main=(TraitClass)t; break; } }
        ClassInfo ci=abc.class_info.get(main.class_info);
        int eiMn = findQName(abc, "flash.external", "ExternalInterface");
        int callMn = findMulti(abc, "call");
        if (callMn < 0) callMn = findQName(abc, "", "call");
        System.out.println("EI="+eiMn+" call="+callMn);
        if (eiMn < 0 || callMn < 0) { System.out.println("missing"); return; }
        int fn = abc.constants.addString("console.log");
        int msg = abc.constants.addString("TAS_PING_EI");
        for (Trait tr: ci.static_traits.traits) {
            String n=traitName(abc,tr);
            if(n.equals("tasOnTick") && tr instanceof TraitMethodGetterSetter) {
                MethodBody body=abc.findBody(((TraitMethodGetterSetter)tr).method_info);
                AVM2Code code=new AVM2Code();
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.FindPropertyStrict, new int[]{eiMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{fn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{msg}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallProperty, new int[]{callMn, 2}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));
                body.max_stack=4; body.max_regs=1; body.max_scope_depth=Math.max(body.max_scope_depth, body.init_scope_depth+1);
                body.exceptions=new ABCException[0];
                MethodInfo mi = abc.method_info.get(((TraitMethodGetterSetter)tr).method_info);
                mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION;
                body.setCode(code);
                System.out.println("Patched tasOnTick to EI ping");
            }
        }
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}
