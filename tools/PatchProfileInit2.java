import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import com.jpexs.decompiler.flash.tags.DoABC2Tag;
import com.jpexs.decompiler.flash.tags.DoABCTag;
import java.io.*; import java.util.*;

public class PatchProfileInit2 {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; return (si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; }catch(Exception e){return "?";} }
    static String nsOf(ABC abc, Multiname m){ try{ if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) return abc.constants.getString(ni);} }catch(Exception e){} return ""; }
    static int findQ(ABC abc,String ns,String name){
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            if(m.kind!=Multiname.QNAME && m.kind!=Multiname.QNAMEA) continue;
            if(name.equals(mn(abc,i)) && ns.equals(nsOf(abc,m))) return i;
        }
        return -1;
    }
    static int req(ABC abc,String ns,String name){ int i=findQ(abc,ns,name); if(i<0) throw new RuntimeException("missing multiname "+ns+":"+name); return i; }

    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        int psClassMn=req(abc,"src.system","ProfileState");
        int instanceMn=req(abc,"","instance");
        int valueMn=req(abc,"","value");
        int[] flags=new int[]{
            req(abc,"","modeUnlockedPayload"), req(abc,"","modeUnlockedClassic"), req(abc,"","modeUnlockedSandbox"), req(abc,"","modeUnlockCheatRevealed"),
            req(abc,"","tutorialBuyLauncher"), req(abc,"","tutorialBuyUpgrade"), req(abc,"","tutorialStages"), req(abc,"","tutorialBoosts"),
            req(abc,"","tutorialBodies"), req(abc,"","tutorialBonusShop"), req(abc,"","tutorialCustomization"), req(abc,"","tutorialHUD"),
            req(abc,"","tutorialMusic"), req(abc,"","tutorialClassicHud"), req(abc,"","tutorialSandbox"), req(abc,"","tutorialPowers"),
            req(abc,"","tutorialPowers2"), req(abc,"","cutsceneViewedStoryEnding")
        };
        int[] safeFlags=new int[]{
            req(abc,"","receivedTutorialGift"), req(abc,"","boughtBundle"), req(abc,"","boughtItems"),
            req(abc,"","boughtUpgrades"), req(abc,"","boughtCheats"), req(abc,"","boughtTimeWarp")
        };
        int tutorialItemPickedMn=req(abc,"","tutorialItemPicked");
        int bonusPointsMn=req(abc,"","bonusPoints");
        int medalsMn=req(abc,"","medals");
        int haveAllMedalsMn=req(abc,"","haveAllMedalsUnlocked");
        int bonusItemsMn=req(abc,"","bonusItems");
        int bonusItemsClassMn=req(abc,"src.system","GameStateBonusItems");
        String[] bonusNames=new String[]{
            "bonusMoney","bonusInterest","bonusStagePower","bonusBoostPower","bonusStageFuel","bonusBoostFuel","bonusImpact","bonusBpPerDay",
            "bonusLaunchPower","bonusWind","bonusDrag","bonusLessObstacles","bonusBetterStart","bonusSpeed","bonusGravity","bonusOverBodiesAndLaunchers",
            "bonusOverStages","bonusOverBoosts","bonusOver","bonusVCR","bonusPowerEarninator","bonusPowerFloatifier","bonusPowerSpeedifier","bonusPowerSmashifier"
        };
        int[] bonusSlots=new int[bonusNames.length];
        for(int bi=0;bi<bonusNames.length;bi++) bonusSlots[bi]=req(abc,"",bonusNames[bi]);
        int levelMn=req(abc,"","level");
        int bonusUnlockedLevelMn=req(abc,"","bonusUnlockedLevel");
        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
            for(Trait t: lists){
                if(!"initProfileState".equals(mn(abc,t.name_index))) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info);
                if(body==null) continue;

                byte[] orig = body.getCodeBytes().clone();
                if((orig[orig.length-1] & 0xFF) != 0x47) throw new RuntimeException("last opcode is not returnvoid");
                if(body.exceptions!=null && body.exceptions.length>0) throw new RuntimeException("exceptions present");

                // Assemble bridge block alone (no branches, so it is position independent).
                AVM2Code bc = new AVM2Code(); bc.code = new ArrayList<AVM2Instruction>();
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{psClassMn}));
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{instanceMn}));
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.Coerce, new int[]{psClassMn}));
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.SetLocal, new int[]{13}));
                for(int f: flags){
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal, new int[]{13}));
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.PushTrue, new int[]{}));
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{f}));
                }
                // lbg.anticheatengine SafeBoolean props: set their .value
                for(int f: safeFlags){
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal, new int[]{13}));
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{f}));
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.PushTrue, new int[]{}));
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{valueMn}));
                }
                // tutorialItemPicked is int
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal, new int[]{13}));
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{1}));
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{tutorialItemPickedMn}));

                // bonusBuffsOn/overLevelsOn are getter-only in beta5.6; skip direct set.
                // Give lots of bonus points (SafeNumber.value) - use PushShort literal
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal, new int[]{13}));
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{bonusPointsMn})); // bonusPoints
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.PushShort, new int[]{30000}));
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{valueMn})); // value

                // Unlock all medals
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal, new int[]{13}));
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{medalsMn})); // medals
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{haveAllMedalsMn, 0})); // haveAllMedalsUnlocked()

                // Max out bonus shop items (level + bonusUnlockedLevel = 103)
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal, new int[]{13}));
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{bonusItemsMn})); // bonusItems
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.Coerce, new int[]{bonusItemsClassMn})); // GameStateBonusItems
                bc.code.add(new AVM2Instruction(0, AVM2Instructions.SetLocal, new int[]{12}));
                for(int bs: bonusSlots){
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal, new int[]{12}));
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{bs}));
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.SetLocal, new int[]{11}));
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal, new int[]{11}));
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{103}));
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{levelMn})); // level
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal, new int[]{11}));
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{103}));
                    bc.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{bonusUnlockedLevelMn})); // bonusUnlockedLevel
                }
                body.setCode(bc);
                byte[] bridge = body.getCodeBytes().clone();

                // Splice bridge in front of the final returnvoid; all existing jump offsets stay valid.
                byte[] neu = new byte[orig.length + bridge.length];
                System.arraycopy(orig, 0, neu, 0, orig.length-1);
                System.arraycopy(bridge, 0, neu, orig.length-1, bridge.length);
                neu[neu.length-1] = orig[orig.length-1];

                body.setCodeBytes(neu);
                body.getCode();
                body.setModified();
                System.out.println("initProfileState: orig="+orig.length+" bridge="+bridge.length+" new="+neu.length);
                found=true;
            }
        }
        if(!found) throw new RuntimeException("initProfileState not found");
        Object tag=swf.getAbcList().get(0);
        if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
        else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}
