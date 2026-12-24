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

public class PatchTasOnTick {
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

    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        TraitClass main=null;
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))) {
            Trait t=sp.getPublicTrait(); if(t instanceof TraitClass){ main=(TraitClass)t; break; }
        }
        if(main==null) throw new RuntimeException("Main not found");
        ClassInfo ci=abc.class_info.get(main.class_info);

        int mainMn = findQName(abc, "src", "Main");
        int pollMn = findQName(abc, "", "tasPollCommands");
        int postMn = findQName(abc, "", "tasPostState");
        int stepMn = findQName(abc, "", "tasStepDayPlanner");
        int abortMn = findQName(abc, "", "tasAbortTick");
        System.out.println("main="+mainMn+" poll="+pollMn+" post="+postMn+" step="+stepMn+" abort="+abortMn);

        MethodBody body=null;
        for (Trait tr: ci.static_traits.traits) {
            String n=traitName(abc,tr);
            if(n.equals("tasOnTick") && tr instanceof TraitMethodGetterSetter) {
                body=abc.findBody(((TraitMethodGetterSetter)tr).method_info);
                MethodInfo __mi = abc.method_info.get(((TraitMethodGetterSetter)tr).method_info);
                __mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION;
                System.out.println("Found tasOnTick method_info="+((TraitMethodGetterSetter)tr).method_info);
                break;
            }
        }
        if(body==null) throw new RuntimeException("tasOnTick not found");

        AVM2Code code=new AVM2Code();
        code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));          // 0
        code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));          // 1
        // try { tasPollCommands() } catch(e) { pop }
        code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn}));       // 2
        code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{pollMn,0}));// 3
        code.code.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0}));              // 4
        code.code.add(new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{}));                // 5
        // try { tasPostState() } catch(e) { pop }
        code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn}));       // 6
        code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{postMn,0}));// 7
        code.code.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0}));              // 8
        code.code.add(new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{}));                // 9
        // try { tasStepDayPlanner() } catch(e) { pop }
        code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn}));       // 10
        code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{stepMn,0}));// 11
        code.code.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0}));              // 12
        code.code.add(new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{}));                // 13
        // try { tasAbortTick() } catch(e) { pop }
        code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn}));       // 14
        code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{abortMn,0}));// 15
        code.code.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0}));              // 16
        code.code.add(new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{}));                // 17
        code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));         // 18

        body.max_stack = 2;
        body.max_regs = 1;
        body.init_scope_depth = body.init_scope_depth; // keep
        body.traits = body.traits; // keep
        body.setCode(code);

        // now fix jump offsets and exceptions using real addresses
        code = body.getCode();
        List<ABCException> exs = new ArrayList<ABCException>();
        int[][] pairs = {{2,3,4,5,6},{6,7,8,9,10},{10,11,12,13,14},{14,15,16,17,18}};
        for (int[] p : pairs) {
            AVM2Instruction jumpIns = code.code.get(p[2]);
            AVM2Instruction afterPop = code.code.get(p[4]);
            long jumpEnd = jumpIns.getAddress() + 4;
            jumpIns.operands[0] = (int)(afterPop.getAddress() - jumpEnd);

            ABCException ex = new ABCException();
            ex.start = (int) code.code.get(p[0]).getAddress();
            ex.end = (int) code.code.get(p[2]).getAddress();
            ex.target = (int) code.code.get(p[3]).getAddress();
            ex.type_index = 0;
            ex.name_index = 0;
            exs.add(ex);
        }
        body.exceptions = exs.toArray(new ABCException[0]);
        body.setCode(code);

        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Patched tasOnTick and saved "+out);
    }
}
