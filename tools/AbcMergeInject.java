import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.ScriptPack;
import com.jpexs.decompiler.flash.abc.types.ClassInfo;
import com.jpexs.decompiler.flash.abc.types.InstanceInfo;
import com.jpexs.decompiler.flash.abc.types.Multiname;
import com.jpexs.decompiler.flash.abc.types.traits.Trait;
import com.jpexs.decompiler.flash.abc.types.traits.TraitClass;
import com.jpexs.decompiler.flash.abc.types.traits.TraitFunction;
import com.jpexs.decompiler.flash.abc.types.traits.TraitMethodGetterSetter;
import com.jpexs.decompiler.flash.abc.types.traits.TraitSlotConst;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.HashSet;
import java.util.IdentityHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

public class AbcMergeInject {
    static String traitName(ABC abc, Trait t) {
        try {
            Multiname m = abc.constants.getMultiname(t.name_index);
            int si = m.name_index;
            if (si <= 0 || si >= abc.constants.getStringCount()) return "";
            return abc.constants.getString(si);
        } catch (Exception e) { return ""; }
    }

    static boolean isTasTrait(ABC abc, Trait t) {
        String n = traitName(abc, t);
        return n.matches("^(tas[A-Za-z0-9_]*|TAS_[A-Za-z0-9_]*)$");
    }

    static TraitClass findMain(ABC abc, SWF swf) throws Exception {
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))) {
            Trait t = sp.getPublicTrait();
            if (t instanceof TraitClass) return (TraitClass) t;
        }
        return null;
    }

    static int findQNameByName(ABC abc, String name) {
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) {
            Multiname m = abc.constants.getMultiname(i);
            if (m == null) continue;
            if (m.kind != Multiname.QNAME && m.kind != Multiname.QNAMEA) continue;
            try {
                int si = m.name_index;
                String n = (si > 0 && si < abc.constants.getStringCount()) ? abc.constants.getString(si) : "";
                if (name.equals(n)) return i;
            } catch (Exception e) {}
        }
        return -1;
    }

    static int remap(Map<Integer,Integer> map, int old) {
        if (old <= 0) return old;
        Integer v = map.get(old);
        return v != null ? v : old;
    }

    static void remapTrait(Trait t, Map<Integer,Integer> stringMap, Map<Integer,Integer> intMap,
                           Map<Integer,Integer> uintMap, Map<Integer,Integer> doubleMap,
                           Map<Integer,Integer> namespaceMap, Map<Integer,Integer> nssetMap,
                           Map<Integer,Integer> multinameMap, Map<Integer,Integer> methodMap,
                           Map<Integer,Integer> methodBodyMap, Map<Integer,Integer> classMap,
                           Map<Integer,Integer> metadataMap) {
        t.name_index = remap(multinameMap, t.name_index);
        if (t.metadata != null) {
            for (int i = 0; i < t.metadata.length; i++) t.metadata[i] = remap(metadataMap, t.metadata[i]);
        }
        if (t instanceof TraitMethodGetterSetter) {
            TraitMethodGetterSetter tm = (TraitMethodGetterSetter) t;
            tm.method_info = remap(methodMap, tm.method_info);
        } else if (t instanceof TraitSlotConst) {
            TraitSlotConst ts = (TraitSlotConst) t;
            ts.type_index = remap(multinameMap, ts.type_index);
            switch (ts.value_kind) {
                case 1: ts.value_index = remap(stringMap, ts.value_index); break;
                case 3: ts.value_index = remap(intMap, ts.value_index); break;
                case 4: ts.value_index = remap(uintMap, ts.value_index); break;
                case 6: ts.value_index = remap(doubleMap, ts.value_index); break;
                case 5: case 8: case 0x16: case 0x17: case 0x18: case 0x19: case 0x1A: case 0x1B:
                    ts.value_index = remap(namespaceMap, ts.value_index); break;
                default: break;
            }
        } else if (t instanceof TraitFunction) {
            TraitFunction tf = (TraitFunction) t;
            tf.method_info = remap(methodMap, tf.method_info);
        } else if (t instanceof TraitClass) {
            TraitClass tc = (TraitClass) t;
            tc.class_info = remap(classMap, tc.class_info);
        }
    }

    public static void main(String[] args) throws Exception {
        if (args.length < 3) {
            System.err.println("Usage: AbcMergeInject <beta.swf> <stable_tas.swf> <out.swf> [maxTraits]");
            System.exit(2);
        }
        String betaPath = args[0];
        String stablePath = args[1];
        String outPath = args[2];

        System.out.println("Opening beta: " + betaPath);
        SWF beta;
        try (FileInputStream fis = new FileInputStream(betaPath)) { beta = new SWF(fis, false); }
        System.out.println("Opening stable: " + stablePath);
        SWF stable;
        try (FileInputStream fis = new FileInputStream(stablePath)) { stable = new SWF(fis, false); }

        ABC betaAbc = beta.getAbcList().get(0).getABC();
        ABC stableAbc = stable.getAbcList().get(0).getABC();

        TraitClass betaMain = findMain(betaAbc, beta);
        TraitClass stableMain = findMain(stableAbc, stable);
        if (betaMain == null) throw new RuntimeException("beta Main not found");
        if (stableMain == null) throw new RuntimeException("stable Main not found");
        System.out.println("Found Main classes");

        ClassInfo betaClass = betaAbc.class_info.get(betaMain.class_info);
        InstanceInfo betaInst = betaAbc.instance_info.get(betaMain.class_info);
        ClassInfo stableClass = stableAbc.class_info.get(stableMain.class_info);
        InstanceInfo stableInst = stableAbc.instance_info.get(stableMain.class_info);

        List<Trait> tasStatic = new ArrayList<Trait>();
        List<Trait> tasInstance = new ArrayList<Trait>();
        Map<Trait, String> nameMap = new IdentityHashMap<Trait, String>();
        for (Trait t : stableClass.static_traits.traits) {
            if (isTasTrait(stableAbc, t)) { tasStatic.add(t); nameMap.put(t, traitName(stableAbc, t)); }
        }
        for (Trait t : stableInst.instance_traits.traits) {
            if (isTasTrait(stableAbc, t)) { tasInstance.add(t); nameMap.put(t, traitName(stableAbc, t)); }
        }
        System.out.println("TAS static traits: " + tasStatic.size());
        System.out.println("TAS instance traits: " + tasInstance.size());

        Set<String> existingStatic = new HashSet<String>();
        for (Trait t : betaClass.static_traits.traits) existingStatic.add(traitName(betaAbc, t));
        Set<String> existingInstance = new HashSet<String>();
        for (Trait t : betaInst.instance_traits.traits) existingInstance.add(traitName(betaAbc, t));

        int origScripts = betaAbc.script_info.size();
        int origClasses = betaAbc.class_info.size();
        int origInstances = betaAbc.instance_info.size();

        Map<Integer,Integer> stringMap = new HashMap<Integer,Integer>();
        Map<Integer,Integer> intMap = new HashMap<Integer,Integer>();
        Map<Integer,Integer> uintMap = new HashMap<Integer,Integer>();
        Map<Integer,Integer> doubleMap = new HashMap<Integer,Integer>();
        Map<Integer,Integer> m4 = new HashMap<Integer,Integer>();
        Map<Integer,Integer> m5 = new HashMap<Integer,Integer>();
        Map<Integer,Integer> m6 = new HashMap<Integer,Integer>();
        Map<Integer,Integer> namespaceMap = new HashMap<Integer,Integer>();
        Map<Integer,Integer> nssetMap = new HashMap<Integer,Integer>();
        Map<Integer,Integer> multinameMap = new HashMap<Integer,Integer>();
        Map<Integer,Integer> methodMap = new HashMap<Integer,Integer>();
        Map<Integer,Integer> methodBodyMap = new HashMap<Integer,Integer>();
        Map<Integer,Integer> classMap = new HashMap<Integer,Integer>();
        Map<Integer,Integer> metadataMap = new HashMap<Integer,Integer>();
        Map<Integer,Integer> scriptMap = new HashMap<Integer,Integer>();

        System.out.println("Merging ABCs...");
        betaAbc.mergeABC(stableAbc,
            stringMap, intMap, uintMap, doubleMap, m4, m5, m6,
            namespaceMap, nssetMap, multinameMap, methodMap, methodBodyMap,
            classMap, metadataMap, scriptMap);
        System.out.println("Merge done. strings=" + betaAbc.constants.getStringCount());
        System.out.println("Maps: str="+stringMap.size()+" int="+intMap.size()+" uint="+uintMap.size()+" dbl="+doubleMap.size()
            +" ns="+namespaceMap.size()+" nsset="+nssetMap.size()+" mn="+multinameMap.size()
            +" method="+methodMap.size()+" body="+methodBodyMap.size()+" class="+classMap.size()+" meta="+metadataMap.size()+" script="+scriptMap.size());
        System.out.println("Orig scripts="+origScripts+" classes="+origClasses+" instances="+origInstances
            +" now scripts="+betaAbc.script_info.size()+" classes="+betaAbc.class_info.size()+" instances="+betaAbc.instance_info.size());

        int limit = args.length >= 4 ? Integer.parseInt(args[3]) : Integer.MAX_VALUE;
        int addedS = 0, addedI = 0;
        for (Trait t : tasStatic) {
            String n = nameMap.get(t);
            if (n == null) n = "";
            if (existingStatic.contains(n)) { System.out.println("skip existing static: " + n); continue; }
            if (addedS >= limit) { continue; }
            remapTrait(t, stringMap, intMap, uintMap, doubleMap, namespaceMap, nssetMap, multinameMap, methodMap, methodBodyMap, classMap, metadataMap);
            if (!n.isEmpty()) {
                int ni = findQNameByName(betaAbc, n);
                if (ni > 0) t.name_index = ni;
            }
            betaClass.static_traits.addTrait(t);
            addedS++;
        }
        for (Trait t : tasInstance) {
            String n = nameMap.get(t);
            if (n == null) n = "";
            if (existingInstance.contains(n)) { System.out.println("skip existing inst: " + n); continue; }
            remapTrait(t, stringMap, intMap, uintMap, doubleMap, namespaceMap, nssetMap, multinameMap, methodMap, methodBodyMap, classMap, metadataMap);
            if (!n.isEmpty()) {
                int ni = findQNameByName(betaAbc, n);
                if (ni > 0) t.name_index = ni;
            }
            betaInst.instance_traits.addTrait(t);
            addedI++;
        }
        System.out.println("Added static=" + addedS + " instance=" + addedI);

        // Trim duplicate scripts/classes/instances appended from stable merge.
        // Keeps merged constants/methods/bodies (needed by TAS traits) but avoids
        // duplicate class/script definitions that can make Ruffle reject the ABC.
        while (betaAbc.script_info.size() > origScripts) betaAbc.script_info.remove(betaAbc.script_info.size()-1);
        while (betaAbc.class_info.size() > origClasses) betaAbc.class_info.remove(betaAbc.class_info.size()-1);
        while (betaAbc.instance_info.size() > origInstances) betaAbc.instance_info.remove(betaAbc.instance_info.size()-1);
        System.out.println("After trim scripts="+betaAbc.script_info.size()+" classes="+betaAbc.class_info.size()+" instances="+betaAbc.instance_info.size());

        System.out.println("Saving: " + outPath);
        Object tag = beta.getAbcList().get(0);
        if (tag instanceof com.jpexs.decompiler.flash.tags.DoABC2Tag) ((com.jpexs.decompiler.flash.tags.DoABC2Tag)tag).setModified(true);
        else if (tag instanceof com.jpexs.decompiler.flash.tags.DoABCTag) ((com.jpexs.decompiler.flash.tags.DoABCTag)tag).setModified(true);
        try (FileOutputStream fos = new FileOutputStream(outPath)) { beta.saveTo(fos); }
        System.out.println("Done. Size: " + new File(outPath).length());
        System.out.println("NOTE: enterFrameTick hook NOT yet applied.");
    }
}
