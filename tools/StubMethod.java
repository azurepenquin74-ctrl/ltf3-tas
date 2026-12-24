import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.ScriptPack;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.*;

public class StubMethod {
    static String traitName(ABC abc, Trait t) {
        try { Multiname m = abc.constants.getMultiname(t.name_index); int si=m.name_index; if(si<=0||si>=abc.constants.getStringCount()) return ""; return abc.constants.getString(si); } catch(Exception e){return "";}
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1], method=args[2];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        for (ScriptPack sp : swf.getScriptPacksByClassNames(java.util.Arrays.asList("src.Main"))) {
            Trait t=sp.getPublicTrait(); if(!(t instanceof TraitClass)) continue; TraitClass tc=(TraitClass)t;
            ClassInfo ci=abc.class_info.get(tc.class_info);
            for (Trait tr: ci.static_traits.traits) {
                String n=traitName(abc,tr);
                if(n.equals(method) && tr instanceof TraitMethodGetterSetter) {
                    TraitMethodGetterSetter tm=(TraitMethodGetterSetter)tr;
                    MethodBody body=abc.findBody(tm.method_info);
                    AVM2Code code=new AVM2Code();
                    code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                    code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                    code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));
                    body.max_stack=1; body.max_regs=1; body.max_scope_depth=Math.max(body.max_scope_depth, body.init_scope_depth+1);
                    body.exceptions=new ABCException[0];
                    MethodInfo mi = abc.method_info.get(tm.method_info);
                    mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION;
                    body.setCode(code);
                    System.out.println("Stubbed "+n);
                }
            }
        }
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}
