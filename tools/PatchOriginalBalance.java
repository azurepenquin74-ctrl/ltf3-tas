import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import com.jpexs.decompiler.flash.tags.DoABC2Tag;
import com.jpexs.decompiler.flash.tags.DoABCTag;
import java.io.*;
import java.util.*;

// Patches src.Main.initSystem so loaderInfo.parameters PoriginalBalance=1 or
// originalBalance=1 sets Global.originalBalance=true before initSystem2 /
// gameplay. This restores the web "Original balance patch" checkbox (the
// release SWF does not have the beta TAS hook in Main.as).
public class PatchOriginalBalance {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "";} }
    static String nsOf(ABC abc,Multiname m){ try{ if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) return abc.constants.getString(ni);} }catch(Exception e){} return ""; }
    static int findQ(ABC abc,String ns,String name){
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            if(m.kind!=Multiname.QNAME && m.kind!=Multiname.QNAMEA) continue;
            if(name.equals(mn(abc,i)) && ns.equals(nsOf(abc,m))) return i;
        }
        return -1;
    }
    static int addQName(ABC abc, String name, int nsKind, String nsName) {
        int nsStr = abc.constants.addString(nsName);
        int nsIdx = abc.constants.addNamespace(nsKind, nsStr);
        Multiname m = new Multiname();
        m.kind = Multiname.QNAME;
        m.name_index = abc.constants.addString(name);
        m.namespace_index = nsIdx;
        m.qname_index = 0;
        return abc.constants.addMultiname(m);
    }
    public static void main(String[] args) throws Exception {
        if (args.length < 2) {
            System.err.println("Usage: PatchOriginalBalance <in.swf> <out.swf>");
            System.exit(2);
        }
        String in = args[0], out = args[1];
        SWF swf; try(FileInputStream fis = new FileInputStream(in)) { swf = new SWF(fis, false); }
        ABC abc = swf.getAbcList().get(0).getABC();
        int loaderInfoMn = findQ(abc, "", "loaderInfo");
        int parametersMn = findQ(abc, "", "parameters");
        int originalBalanceMn = findQ(abc, "", "originalBalance");
        int pOriginalBalanceMn = findQ(abc, "", "PoriginalBalance");
        if (pOriginalBalanceMn < 0) pOriginalBalanceMn = addQName(abc, "PoriginalBalance", Namespace.KIND_PACKAGE, "");
        if (loaderInfoMn < 0) loaderInfoMn = addQName(abc, "loaderInfo", Namespace.KIND_PACKAGE, "");
        if (parametersMn < 0) parametersMn = addQName(abc, "parameters", Namespace.KIND_PACKAGE, "");
        if (originalBalanceMn < 0) originalBalanceMn = addQName(abc, "originalBalance", Namespace.KIND_PACKAGE, "");
        int globalClassMn = findQ(abc, "src.system", "Global");
        int str1 = abc.constants.addString("1");
        System.out.println("OriginalBalance mns: loaderInfo=" + loaderInfoMn + " parameters=" + parametersMn
            + " originalBalance=" + originalBalanceMn + " PoriginalBalance=" + pOriginalBalanceMn
            + " Global=" + globalClassMn + " str1=" + str1);
        if (globalClassMn < 0) throw new RuntimeException("Global class multiname not found");

        boolean found = false;
        for (int ci = 0; ci < abc.class_info.size(); ci++) {
            InstanceInfo ii = abc.instance_info.get(ci);
            if (!"Main".equals(mn(abc, ii.name_index)) || !"src".equals(nsOf(abc, abc.constants.getMultiname(ii.name_index)))) continue;
            for (Trait t : ii.instance_traits.traits) {
                if (!"initSystem".equals(mn(abc, t.name_index))) continue;
                if (!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm = (TraitMethodGetterSetter) t;
                MethodBody body = abc.findBody(tm.method_info);
                if (body == null) continue;
                AVM2Code code = body.getCode();
                int insertPos = 0;
                if (code.code.size() >= 2
                    && code.code.get(0).definition.instructionCode == AVM2Instructions.GetLocal0
                    && code.code.get(1).definition.instructionCode == AVM2Instructions.PushScope) {
                    insertPos = 2;
                }
                // try { var p:Object = this.loaderInfo.parameters;
                //   if (p != null) {
                //     if (p.PoriginalBalance == "1") Global.originalBalance = true;
                //     else if (p.originalBalance == "1") Global.originalBalance = true;
                //   }
                // } catch {}
                // Safe without try/catch: loaderInfo.parameters is always an
                // object in Ruffle; missing dynamic fields yield undefined and
                // the IfNe comparison simply takes the skip branch.
                ArrayList<AVM2Instruction> bl = new ArrayList<AVM2Instruction>();
                bl.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{})); // 0
                bl.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{loaderInfoMn})); // 1
                bl.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{parametersMn})); // 2
                bl.add(new AVM2Instruction(0, AVM2Instructions.SetLocal2, new int[]{})); // 3
                bl.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); // 4
                bl.add(new AVM2Instruction(0, AVM2Instructions.PushNull, new int[]{})); // 5
                int jNull = bl.size(); bl.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); // 6 -> Lcheck
                bl.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0})); // 7 -> Lend
                int lCheck = bl.size(); // 8
                bl.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); // 8
                bl.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{pOriginalBalanceMn})); // 9
                bl.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{str1})); // 10
                int jP = bl.size(); bl.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); // 11 -> Lsecond
                bl.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{globalClassMn})); // 12
                bl.add(new AVM2Instruction(0, AVM2Instructions.PushTrue, new int[]{})); // 13
                bl.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{originalBalanceMn})); // 14
                bl.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0})); // 15 -> Lend
                int lSecond = bl.size(); // 16
                bl.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); // 16
                bl.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{originalBalanceMn})); // 17
                bl.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{str1})); // 18
                int jO = bl.size(); bl.add(new AVM2Instruction(0, AVM2Instructions.IfNe, new int[]{0})); // 19 -> Lend
                bl.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{globalClassMn})); // 20
                bl.add(new AVM2Instruction(0, AVM2Instructions.PushTrue, new int[]{})); // 21
                bl.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{originalBalanceMn})); // 22
                int lEnd = bl.size(); // 23 (afterBlock index)
                int bsize = bl.size();
                for (int k = 0; k < bsize; k++) code.insertInstruction(insertPos + k, bl.get(k), body);
                AVM2Instruction afterBlock = code.code.get(insertPos + bsize);
                int[][] jumps = new int[][]{{jNull, lCheck}, {7, lEnd}, {jP, lSecond}, {15, lEnd}, {jO, lEnd}};
                for (int[] jt : jumps) {
                    AVM2Instruction jumpIns = code.code.get(insertPos + jt[0]);
                    AVM2Instruction target = jt[1] >= bsize ? afterBlock : code.code.get(insertPos + jt[1]);
                    long jumpEnd = jumpIns.getAddress() + jumpIns.getBytesLength();
                    jumpIns.operands[0] = (int) (target.getAddress() - jumpEnd);
                }
                body.max_stack = Math.max(body.max_stack, 4);
                body.max_regs = Math.max(body.max_regs, 3);
                body.setCode(code);
                body.setModified();
                System.out.println("Patched Main.initSystem loaderInfo.parameters balance hook (code " + code.code.size() + ")");
                found = true;
            }
        }
        if (!found) throw new RuntimeException("Main.initSystem not found");
        Object tag = swf.getAbcList().get(0);
        if (tag instanceof DoABC2Tag) ((DoABC2Tag) tag).setModified(true);
        else if (tag instanceof DoABCTag) ((DoABCTag) tag).setModified(true);
        try (FileOutputStream fos = new FileOutputStream(out)) { swf.saveTo(fos); }
        System.out.println("Saved " + out);
    }
}
