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

// Share-copy profile patch: appends a block to ProfileState.initProfileState that
//  - sets all 24 GameStateBonusItems fields to level 103 and bonusUnlockedLevel 103
//  - sets optionBonusUpgradesMode = "On" (enables bonusBuffsOn / overLevelsOn)
//  - sets every ProfileState tutorial* boolean to true, tutorialItemPicked = 1,
//    and receivedTutorialGift.value = true (all tutorial popups/gifts completed)
//  - calls ps.medals.haveAllMedalsUnlocked() (all medals unlocked)
//  - sets all Black Market paid flags true: boughtBundle, boughtItems,
//    boughtUpgrades, boughtCheats, boughtTimeWarp, boughtAutopilot
// Does NOT change cash, bonusPoints, item unlock keys, modes, or gameplay physics.
public class PatchShareBonusTutorials {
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

    static int findClass(ABC abc, String exactSuffix) {
        for (int ci = 0; ci < abc.class_info.size(); ci++) {
            String cname = qn(abc, abc.instance_info.get(ci).name_index);
            int col = cname.lastIndexOf(':');
            String shortName = col >= 0 ? cname.substring(col + 1) : cname;
            if (shortName.equals(exactSuffix)) return ci;
        }
        return -1;
    }

    static Trait findTrait(List<Trait> traits, String name) {
        for (Trait t : traits) if (name.equals(mn(abcRef.get(), t.name_index))) return t;
        return null;
    }

    // Small holder so helper can access ABC without threading it everywhere.
    static ThreadLocal<ABC> abcRef = new ThreadLocal<ABC>();

    static void add(AVM2Code code, int ins) {
        code.code.add(new AVM2Instruction(0, ins, new int[]{}));
    }
    static void add(AVM2Code code, int ins, int operand) {
        code.code.add(new AVM2Instruction(0, ins, new int[]{operand}));
    }

    public static void main(String[] args) throws Exception {
        String in = args[0], out = args[1];
        SWF swf;
        try (FileInputStream fis = new FileInputStream(in)) { swf = new SWF(fis, false); }
        ABC abc = swf.getAbcList().get(0).getABC();
        abcRef.set(abc);

        int profileCi = findClass(abc, "ProfileState");
        int bonusCi = findClass(abc, "GameStateBonusItems");
        int itemCi = findClass(abc, "GameStateItem");
        int safeBoolCi = findClass(abc, "SafeBoolean");
        int medalsCi = findClass(abc, "Medals");
        if (profileCi < 0 || bonusCi < 0 || itemCi < 0 || safeBoolCi < 0 || medalsCi < 0) {
            throw new RuntimeException("Missing class: profile=" + profileCi + " bonus=" + bonusCi + " item=" + itemCi + " safeBool=" + safeBoolCi + " medals=" + medalsCi);
        }
        InstanceInfo pii = abc.instance_info.get(profileCi);
        List<Trait> pInst = pii.instance_traits.traits;
        List<Trait> pStatic = abc.class_info.get(profileCi).static_traits.traits;

        Trait instanceGetter = findTrait(pStatic, "instance");
        if (instanceGetter == null) throw new RuntimeException("ProfileState.instance getter not found");
        Trait bonusItemsTrait = findTrait(pInst, "bonusItems");
        if (bonusItemsTrait == null) throw new RuntimeException("ProfileState.bonusItems not found");
        Trait optionModeTrait = findTrait(pInst, "optionBonusUpgradesMode");
        if (optionModeTrait == null) throw new RuntimeException("optionBonusUpgradesMode not found");
        Trait receivedGiftTrait = findTrait(pInst, "receivedTutorialGift");
        Trait itemPickedTrait = findTrait(pInst, "tutorialItemPicked");
        if (receivedGiftTrait == null || itemPickedTrait == null) throw new RuntimeException("tutorial gift/picked fields not found");

        Trait medalsTrait = findTrait(pInst, "medals");
        if (medalsTrait == null) throw new RuntimeException("ProfileState.medals not found");
        Trait allMedalsTrait = findTrait(abc.instance_info.get(medalsCi).instance_traits.traits, "haveAllMedalsUnlocked");
        if (allMedalsTrait == null) throw new RuntimeException("Medals.haveAllMedalsUnlocked not found");

        String[] blackMarketFlagNames = new String[]{"boughtBundle","boughtItems","boughtUpgrades","boughtCheats","boughtTimeWarp","boughtAutopilot"};
        List<Trait> blackMarketFlags = new ArrayList<Trait>();
        for (String fn : blackMarketFlagNames) {
            Trait ft = findTrait(pInst, fn);
            if (ft == null) throw new RuntimeException("ProfileState." + fn + " not found");
            blackMarketFlags.add(ft);
        }

        List<Trait> bonusFields = new ArrayList<Trait>();
        for (Trait t : abc.instance_info.get(bonusCi).instance_traits.traits) {
            String n = mn(abc, t.name_index);
            if (n.startsWith("bonus")) bonusFields.add(t);
        }
        if (bonusFields.size() != 24) throw new RuntimeException("Expected 24 bonus item fields, found " + bonusFields.size());

        List<Trait> itemInst = abc.instance_info.get(itemCi).instance_traits.traits;
        Trait levelTrait = findTrait(itemInst, "level");
        Trait bonusUnlockedTrait = findTrait(itemInst, "bonusUnlockedLevel");
        if (levelTrait == null || bonusUnlockedTrait == null) throw new RuntimeException("GameStateItem level/bonusUnlockedLevel not found");

        Trait safeValueTrait = findTrait(abc.instance_info.get(safeBoolCi).instance_traits.traits, "value");
        if (safeValueTrait == null) throw new RuntimeException("SafeBoolean.value trait not found");

        List<Trait> tutorialBools = new ArrayList<Trait>();
        for (Trait t : pInst) {
            String n = mn(abc, t.name_index);
            if (n.startsWith("tutorial") && !n.equals("tutorialItemPicked")) tutorialBools.add(t);
        }
        if (tutorialBools.size() < 13) throw new RuntimeException("Expected >=13 tutorial bool fields, found " + tutorialBools.size());

        int onStr = -1;
        for (int i = 1; i < abc.constants.getStringCount(); i++) {
            if ("On".equals(abc.constants.getString(i))) { onStr = i; break; }
        }
        if (onStr < 0) throw new RuntimeException("String constant 'On' not found");

        Trait initTrait = findTrait(pStatic, "initProfileState");
        if (initTrait == null || !(initTrait instanceof TraitMethodGetterSetter)) throw new RuntimeException("initProfileState not found");
        MethodBody body = abc.findBody(((TraitMethodGetterSetter) initTrait).method_info);
        if (body == null) throw new RuntimeException("initProfileState body not found");
        if (body.exceptions != null && body.exceptions.length > 0) throw new RuntimeException("initProfileState has exceptions");
        byte[] orig = body.getCodeBytes().clone();
        if ((orig[orig.length - 1] & 0xFF) != 0x47) throw new RuntimeException("initProfileState last opcode is not returnvoid");

        AVM2Code bc = new AVM2Code();
        bc.code = new ArrayList<AVM2Instruction>();
        int profileClassMn = abc.instance_info.get(profileCi).name_index;
        int bonusClassMn = abc.instance_info.get(bonusCi).name_index;

        // var ps:ProfileState = ProfileState.instance;
        add(bc, AVM2Instructions.GetLex, profileClassMn);
        add(bc, AVM2Instructions.GetProperty, instanceGetter.name_index);
        add(bc, AVM2Instructions.Coerce, profileClassMn);
        add(bc, AVM2Instructions.SetLocal, 13);

        // ps.optionBonusUpgradesMode = "On";
        add(bc, AVM2Instructions.GetLocal, 13);
        add(bc, AVM2Instructions.PushString, onStr);
        add(bc, AVM2Instructions.SetProperty, optionModeTrait.name_index);

        // var bi:GameStateBonusItems = ps.bonusItems;
        add(bc, AVM2Instructions.GetLocal, 13);
        add(bc, AVM2Instructions.GetProperty, bonusItemsTrait.name_index);
        add(bc, AVM2Instructions.Coerce, bonusClassMn);
        add(bc, AVM2Instructions.SetLocal, 12);

        // every bonus item: level = 103; bonusUnlockedLevel = 103;
        for (Trait bf : bonusFields) {
            add(bc, AVM2Instructions.GetLocal, 12);
            add(bc, AVM2Instructions.GetProperty, bf.name_index);
            add(bc, AVM2Instructions.SetLocal, 11);
            add(bc, AVM2Instructions.GetLocal, 11);
            add(bc, AVM2Instructions.PushShort, 103);
            add(bc, AVM2Instructions.SetProperty, levelTrait.name_index);
            add(bc, AVM2Instructions.GetLocal, 11);
            add(bc, AVM2Instructions.PushShort, 103);
            add(bc, AVM2Instructions.SetProperty, bonusUnlockedTrait.name_index);
        }

        // ps.medals.haveAllMedalsUnlocked();
        add(bc, AVM2Instructions.GetLocal, 13);
        add(bc, AVM2Instructions.GetProperty, medalsTrait.name_index);
        bc.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{allMedalsTrait.name_index, 0}));

        // black-market paid unlocks: ps.bought*.value = true
        for (Trait bf : blackMarketFlags) {
            add(bc, AVM2Instructions.GetLocal, 13);
            add(bc, AVM2Instructions.GetProperty, bf.name_index);
            add(bc, AVM2Instructions.PushTrue);
            add(bc, AVM2Instructions.SetProperty, safeValueTrait.name_index);
        }

        // tutorial booleans -> true
        for (Trait tb : tutorialBools) {
            add(bc, AVM2Instructions.GetLocal, 13);
            add(bc, AVM2Instructions.PushTrue);
            add(bc, AVM2Instructions.SetProperty, tb.name_index);
        }
        // ps.tutorialItemPicked = 1;
        add(bc, AVM2Instructions.GetLocal, 13);
        add(bc, AVM2Instructions.PushByte, 1);
        add(bc, AVM2Instructions.SetProperty, itemPickedTrait.name_index);
        // ps.receivedTutorialGift.value = true;
        add(bc, AVM2Instructions.GetLocal, 13);
        add(bc, AVM2Instructions.GetProperty, receivedGiftTrait.name_index);
        add(bc, AVM2Instructions.PushTrue);
        add(bc, AVM2Instructions.SetProperty, safeValueTrait.name_index);

        body.max_stack = Math.max(body.max_stack, 4);
        body.max_regs = Math.max(body.max_regs, 14);
        body.setCode(bc);
        byte[] bridge = body.getCodeBytes().clone();
        byte[] neu = new byte[orig.length + bridge.length];
        System.arraycopy(orig, 0, neu, 0, orig.length - 1);
        System.arraycopy(bridge, 0, neu, orig.length - 1, bridge.length);
        neu[neu.length - 1] = orig[orig.length - 1];
        body.setCodeBytes(neu);
        body.getCode();
        body.setModified();

        System.out.println("Patched initProfileState bridge: orig=" + orig.length + " bridge=" + bridge.length + " new=" + neu.length);
        System.out.println("  bonus item fields (" + bonusFields.size() + ") set to level 103 / bonusUnlockedLevel 103:");
        StringBuilder names = new StringBuilder();
        for (Trait bf : bonusFields) { if (names.length() > 0) names.append(","); names.append(mn(abc, bf.name_index)); }
        System.out.println("    " + names);
        System.out.println("  optionBonusUpgradesMode = On");
        System.out.println("  tutorial bools set true (" + tutorialBools.size() + "):");
        StringBuilder tn = new StringBuilder();
        for (Trait tb : tutorialBools) { if (tn.length() > 0) tn.append(","); tn.append(mn(abc, tb.name_index)); }
        System.out.println("    " + tn);
        System.out.println("  tutorialItemPicked = 1; receivedTutorialGift.value = true");
        System.out.println("  medals.haveAllMedalsUnlocked() called");
        StringBuilder bn = new StringBuilder();
        for (String fn : blackMarketFlagNames) { if (bn.length() > 0) bn.append(","); bn.append(fn); }
        System.out.println("  black market flags set true: " + bn);

        Object tag = swf.getAbcList().get(0);
        if (tag instanceof DoABC2Tag) ((DoABC2Tag) tag).setModified(true);
        else if (tag instanceof DoABCTag) ((DoABCTag) tag).setModified(true);
        try (FileOutputStream fos = new FileOutputStream(out)) { swf.saveTo(fos); }
        System.out.println("Saved " + out);
    }
}
