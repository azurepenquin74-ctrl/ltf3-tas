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

public class PatchBridgeStub {
    static String traitName(ABC abc, Trait t) {
        try { Multiname m = abc.constants.getMultiname(t.name_index); int si=m.name_index; if(si<=0||si>=abc.constants.getStringCount()) return ""; return abc.constants.getString(si); } catch(Exception e){return "";}
    }
    static void stubReturnObject(ABC abc, MethodBody body) {
        AVM2Code code=new AVM2Code();
        code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
        code.code.add(new AVM2Instruction(0, AVM2Instructions.NewObject, new int[]{0}));
        code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnValue, new int[]{}));
        body.max_stack=1; body.max_regs=1; body.max_scope_depth=Math.max(body.max_scope_depth, body.init_scope_depth+1);
        body.exceptions=new ABCException[0];
        body.setCode(code);
    }
    static void stubReturnString(ABC abc, MethodBody body, String val) {
        int strIdx = abc.constants.addString(val);
        AVM2Code code=new AVM2Code();
        code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
        code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{strIdx}));
        code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnValue, new int[]{}));
        body.max_stack=1; body.max_regs=2; body.max_scope_depth=Math.max(body.max_scope_depth, body.init_scope_depth+1);
        body.exceptions=new ABCException[0];
        body.setCode(code);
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
        for (Trait tr: ci.static_traits.traits) {
            String n=traitName(abc,tr);
            if(!(tr instanceof TraitMethodGetterSetter)) continue;
            MethodBody body=abc.findBody(((TraitMethodGetterSetter)tr).method_info);
                    MethodInfo __mi = abc.method_info.get(((TraitMethodGetterSetter)tr).method_info);
                    __mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION;
            if(body==null) continue;
            if(n.equals("tasBuildState")) { stubReturnObject(abc, body); System.out.println("stubbed tasBuildState"); }
            if(n.equals("tasToJson")) { stubReturnString(abc, body, "{}"); System.out.println("stubbed tasToJson"); }
        }
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}
