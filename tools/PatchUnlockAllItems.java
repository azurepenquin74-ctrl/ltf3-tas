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

// Standalone base-game "unlock all items" patch.
// Makes every unlock-key-gated shop item available from the start:
//   ProfileState.hasItemUnlockKey(...) -> true
//   ShopMenuScreen.isPlaceholder(...)  -> false
// Does NOT unlock music, upgrades, upgrades-shop flags, medals, bonus items,
// cash, modes, or cheats.
public class PatchUnlockAllItems {
    static String qn(ABC abc, int idx) {
        try {
            Multiname m = abc.constants.getMultiname(idx);
            if (m == null) return "";
            int si = m.name_index;
            String n = (si > 0 && si < abc.constants.getStringCount()) ? abc.constants.getString(si) : "";
            String ns = "";
            if (m.namespace_index > 0) {
                int ni = abc.constants.getNamespace(m.namespace_index).name_index;
                if (ni > 0) ns = abc.constants.getString(ni);
            }
            return ns + ":" + n;
        } catch (Exception e) { return "?"; }
    }

    static String mn(ABC abc, int idx) {
        try {
            Multiname m = abc.constants.getMultiname(idx);
            if (m == null) return "";
            int si = m.name_index;
            return (si > 0 && si < abc.constants.getStringCount()) ? abc.constants.getString(si) : "";
        } catch (Exception e) { return "?"; }
    }

    public static void main(String[] args) throws Exception {
        String in = args[0], out = args[1];
        SWF swf;
        try (FileInputStream fis = new FileInputStream(in)) { swf = new SWF(fis, false); }
        ABC abc = swf.getAbcList().get(0).getABC();
        int patchedItem = 0, patchedPlaceholder = 0;
        for (int ci = 0; ci < abc.class_info.size(); ci++) {
            InstanceInfo ii = abc.instance_info.get(ci);
            String cname = qn(abc, ii.name_index);
            List<Trait> lists = new ArrayList<Trait>();
            lists.addAll(abc.class_info.get(ci).static_traits.traits);
            lists.addAll(ii.instance_traits.traits);
            for (Trait t : lists) {
                String n = mn(abc, t.name_index);
                boolean itemKey = false, placeholder = false;
                if (cname.contains("ProfileState") && n.equals("hasItemUnlockKey")) itemKey = true;
                if (cname.contains("ShopMenuScreen") && n.equals("isPlaceholder")) placeholder = true;
                if (!itemKey && !placeholder) continue;
                if (!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm = (TraitMethodGetterSetter) t;
                MethodBody body = abc.findBody(tm.method_info);
                MethodInfo mi = abc.method_info.get(tm.method_info);
                if (body == null || mi == null) continue;
                AVM2Code code = new AVM2Code();
                code.code = new ArrayList<AVM2Instruction>();
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                code.code.add(new AVM2Instruction(0, itemKey ? AVM2Instructions.PushTrue : AVM2Instructions.PushFalse, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnValue, new int[]{}));
                body.max_stack = Math.max(body.max_stack, 1);
                body.max_regs = Math.max(body.max_regs, 2);
                body.traits = body.traits != null ? body.traits : new Traits();
                body.exceptions = new ABCException[0];
                body.setCode(code);
                body.setModified();
                mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION;
                mi.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS;
                mi.flags &= ~MethodInfo.FLAG_NEED_REST;
                System.out.println("Patched " + cname + "::" + n + " -> " + (itemKey ? "true" : "false"));
                if (itemKey) patchedItem++; else patchedPlaceholder++;
            }
        }
        System.out.println("Patched count=" + (patchedItem + patchedPlaceholder) + " (itemKey=" + patchedItem + ", placeholder=" + patchedPlaceholder + ")");
        if (patchedItem < 1) throw new RuntimeException("ProfileState.hasItemUnlockKey not found");
        if (patchedPlaceholder < 1) throw new RuntimeException("ShopMenuScreen.isPlaceholder not found");
        Object tag = swf.getAbcList().get(0);
        if (tag instanceof DoABC2Tag) ((DoABC2Tag) tag).setModified(true);
        else if (tag instanceof DoABCTag) ((DoABCTag) tag).setModified(true);
        try (FileOutputStream fos = new FileOutputStream(out)) { swf.saveTo(fos); }
        System.out.println("Saved " + out);
    }
}
