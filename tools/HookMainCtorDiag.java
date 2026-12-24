import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.ScriptPack;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import com.jpexs.decompiler.flash.tags.DoABC2Tag;
import com.jpexs.decompiler.flash.tags.DoABCTag;
import java.io.*;
import java.util.*;
public class HookMainCtorDiag {
    static int findQName(ABC abc, String ns, String name) {
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) {
            Multiname m = abc.constants.getMultiname(i); if (m == null) continue;
            if (m.kind != Multiname.QNAME && m.kind != Multiname.QNAMEA) continue;
            try { int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue;
                String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);}
                if(ns.equals(nsn)) return i; } catch(Exception e){} }
        return -1;
    }
    static int findQNameAnyNsEmpty(ABC abc, String name) {
        int fallback=-1; for(int i=1;i<abc.constants.getMultinameCount();i++){ Multiname m=abc.constants.getMultiname(i); if(m==null) continue; if(m.kind!=Multiname.QNAME&&m.kind!=Multiname.QNAMEA) continue; try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue; String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);} if(nsn.isEmpty()) return i; if(fallback<0) fallback=i; }catch(Exception e){} } return fallback;
    }
    public static void main(String[] args) throws Exception {
        String inPath=args[0], outPath=args[1];
        SWF swf; try (FileInputStream fis=new FileInputStream(inPath)) { swf=new SWF(fis,false); }
        ABC abc = swf.getAbcList().get(0).getABC();
        TraitClass main = null;
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))) { Trait t=sp.getPublicTrait(); if(t instanceof TraitClass){ main=(TraitClass)t; break; } }
        if (main==null) throw new RuntimeException("Main not found");
        InstanceInfo ii = abc.instance_info.get(main.class_info);
        MethodBody body = abc.findBody(ii.iinit_index);
        if (body==null) throw new RuntimeException("ctor body not found");
        int eiMn = findQName(abc, "flash.external", "ExternalInterface");
        int callMn = findQNameAnyNsEmpty(abc, "call");
        int sEval = abc.constants.addString("eval");
        int sMark = abc.constants.addString("window.__ORIG_CTOR_RAN=1;console.log('ORIG_CTOR_RAN')");
        System.out.println("ei="+eiMn+" call="+callMn);
        AVM2Code code = body.getCode();
        int insertPos = (code.code.size()>=2 && code.code.get(0).definition.instructionCode==AVM2Instructions.GetLocal0 && code.code.get(1).definition.instructionCode==AVM2Instructions.PushScope) ? 2 : 0;
        AVM2Instruction g1=new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn});
        AVM2Instruction p1=new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sEval});
        AVM2Instruction p2=new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sMark});
        AVM2Instruction c1=new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{callMn, 2});
        AVM2Instruction jump=new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0});
        AVM2Instruction pop=new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{});
        code.insertInstruction(insertPos, g1, body);
        code.insertInstruction(insertPos+1, p1, body);
        code.insertInstruction(insertPos+2, p2, body);
        code.insertInstruction(insertPos+3, c1, body);
        code.insertInstruction(insertPos+4, jump, body);
        code.insertInstruction(insertPos+5, pop, body);
        AVM2Instruction jumpIns = code.code.get(insertPos+4);
        AVM2Instruction popIns = code.code.get(insertPos+5);
        AVM2Instruction afterPop = code.code.get(insertPos+6);
        long jumpEnd = jumpIns.getAddress() + 4;
        jumpIns.operands[0] = (int)(afterPop.getAddress() - jumpEnd);
        ABCException ex = new ABCException();
        ex.start = (int) code.code.get(insertPos).getAddress();
        ex.end = (int) code.code.get(insertPos+4).getAddress();
        ex.target = (int) popIns.getAddress();
        ex.type_index = 0; ex.name_index = 0;
        List<ABCException> exList = new ArrayList<ABCException>();
        if (body.exceptions != null) for (ABCException e : body.exceptions) exList.add(e);
        exList.add(ex); body.exceptions = exList.toArray(new ABCException[0]);
        if (body.max_stack < 4) body.max_stack = 4;
        body.max_scope_depth = Math.max(body.max_scope_depth, body.init_scope_depth+2);
        body.setCode(code); body.setModified();
        Object tag = swf.getAbcList().get(0);
        if (tag instanceof DoABC2Tag) ((DoABC2Tag)tag).setModified(true);
        else if (tag instanceof DoABCTag) ((DoABCTag)tag).setModified(true);
        try (FileOutputStream fos=new FileOutputStream(outPath)) { swf.saveTo(fos); }
        System.out.println("Saved "+outPath);
    }
}
