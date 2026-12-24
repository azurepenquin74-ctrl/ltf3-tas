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

public class PingBridge {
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
            try {
                int si = m.name_index;
                String n = (si > 0 && si < abc.constants.getStringCount()) ? abc.constants.getString(si) : "";
                if (!name.equals(n)) continue;
                String nsn = nsName(abc, m);
                if (ns.equals(nsn)) return i;
            } catch (Exception e) {}
        }
        return -1;
    }
    static int findOrAddQName(ABC abc, String ns, String name) {
        // prefer kind 9 (Multiname) for property/call names
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) {
            Multiname m = abc.constants.getMultiname(i);
            if (m == null) continue;
            if (m.kind != Multiname.MULTINAME && m.kind != Multiname.MULTINAMEA) continue;
            try { int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(name.equals(n)) return i; } catch(Exception e){}
        }
        int f = findQName(abc, ns, name);
        if (f > 0) return f;
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) {
            Multiname m = abc.constants.getMultiname(i);
            if (m == null) continue;
            if (m.kind != Multiname.QNAME && m.kind != Multiname.QNAMEA) continue;
            try { int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(name.equals(n)) return i; } catch(Exception e){}
        }
        return -1;
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        TraitClass main=null;
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))) {
            Trait t=sp.getPublicTrait(); if(t instanceof TraitClass){ main=(TraitClass)t; break; }
        }
        ClassInfo ci=abc.class_info.get(main.class_info);

        int urlLoaderMn = findQName(abc, "flash.net", "URLLoader");
        int urlRequestMn = findQName(abc, "flash.net", "URLRequest");
        int loadMn = findOrAddQName(abc, "", "load");
        int methodMn = findOrAddQName(abc, "", "method");
        int dataMn = findOrAddQName(abc, "", "data");
        int contentTypeMn = findOrAddQName(abc, "", "contentType");
        System.out.println("URLLoader="+urlLoaderMn+" URLRequest="+urlRequestMn+" load="+loadMn+" method="+methodMn+" data="+dataMn+" ct="+contentTypeMn);
        if (urlLoaderMn < 0 || urlRequestMn < 0 || loadMn < 0 || methodMn < 0 || dataMn < 0 || contentTypeMn < 0) {
            System.out.println("Missing multinames");
            return;
        }
        int urlStr = abc.constants.addString("/api/tas/state?cid=default&ping=1");
        int postStr = abc.constants.addString("POST");
        int jsonStr = abc.constants.addString("{\"ping\":true}");
        int ctStr = abc.constants.addString("application/json");

        for (Trait tr: ci.static_traits.traits) {
            String n=traitName(abc,tr);
            if(n.equals("tasOnTick") && tr instanceof TraitMethodGetterSetter) {
                MethodBody body=abc.findBody(((TraitMethodGetterSetter)tr).method_info);
                MethodInfo __mi = abc.method_info.get(((TraitMethodGetterSetter)tr).method_info);
                __mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION;
                AVM2Code code=new AVM2Code();
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                // findpropstrict URLLoader; constructprop URLLoader,0
                code.code.add(new AVM2Instruction(0, AVM2Instructions.FindPropertyStrict, new int[]{urlLoaderMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ConstructProp, new int[]{urlLoaderMn, 0}));
                // findpropstrict URLRequest; pushstring url; constructprop URLRequest,1
                code.code.add(new AVM2Instruction(0, AVM2Instructions.FindPropertyStrict, new int[]{urlRequestMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{urlStr}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ConstructProp, new int[]{urlRequestMn, 1}));
                // dup; pushstring POST; setproperty method
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Dup, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{postStr}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{methodMn}));
                // dup; pushstring json; setproperty data
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Dup, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{jsonStr}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{dataMn}));
                // dup; pushstring contentType; setproperty contentType
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Dup, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{ctStr}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{contentTypeMn}));
                // callpropvoid load, 1
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{loadMn, 1}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));
                body.max_stack=4; body.max_regs=1; body.max_scope_depth=Math.max(body.max_scope_depth, body.init_scope_depth+1);
                body.exceptions=new ABCException[0];
                body.setCode(code);
                System.out.println("Patched tasOnTick to POST ping");
            }
        }
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}
