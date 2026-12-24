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

public class PatchBridgeInline {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static int findQName(ABC abc, String ns, String name) {
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) { Multiname m = abc.constants.getMultiname(i); if (m == null) continue; if (m.kind != Multiname.QNAME && m.kind != Multiname.QNAMEA) continue; try { int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue; String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);} if(ns.equals(nsn)) return i; } catch(Exception e){} } return -1; }
    static int findQNameAnyNsEmpty(ABC abc, String name) { int fallback=-1; for(int i=1;i<abc.constants.getMultinameCount();i++){ Multiname m=abc.constants.getMultiname(i); if(m==null) continue; if(m.kind!=Multiname.QNAME&&m.kind!=Multiname.QNAMEA) continue; try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue; String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);} if(nsn.isEmpty()) return i; if(fallback<0) fallback=i; }catch(Exception e){} } return fallback; }
    static int addQName(ABC abc, String name, int nsKind, String nsName) {
        int nsStr = abc.constants.addString(nsName);
        int nsIdx = abc.constants.addNamespace(nsKind, nsStr);
        Multiname m = new Multiname(); m.kind = Multiname.QNAME; m.name_index = abc.constants.addString(name); m.namespace_index = nsIdx; m.qname_index = 0;
        return abc.constants.addMultiname(m);
    }
    static TraitMethodGetterSetter findStaticMethod(ABC abc, int classIdx, String name) {
        for (Trait t : abc.class_info.get(classIdx).static_traits.traits) {
            if (t instanceof TraitMethodGetterSetter && name.equals(mn(abc, t.name_index))) return (TraitMethodGetterSetter) t;
        }
        return null;
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();

        int mainMn = findQName(abc, "src", "Main");
        int eiMn = findQName(abc, "flash.external", "ExternalInterface");
        int addCbMn = findQNameAnyNsEmpty(abc, "addCallback");
        if (addCbMn < 0) addCbMn = addQName(abc, "addCallback", Namespace.KIND_PACKAGE, "");
        if (mainMn<0||eiMn<0) throw new RuntimeException("missing");

        int mainClassIdx = -1;
        for(int ci=0; ci<abc.class_info.size(); ci++){ if(abc.instance_info.get(ci).name_index == mainMn){ mainClassIdx = ci; break; } }
        if(mainClassIdx < 0) throw new RuntimeException("Main not found");

        // repurpose quitGame as tasGetInfo, showOptionsMenu as tasGetState
        TraitMethodGetterSetter tInfo = findStaticMethod(abc, mainClassIdx, "quitGame");
        TraitMethodGetterSetter tState = findStaticMethod(abc, mainClassIdx, "showOptionsMenu");
        if (tInfo==null || tState==null) throw new RuntimeException("repurpose targets not found");

        int sName = abc.constants.addString("name");
        int sBridge = abc.constants.addString("LTF3 TAS Bridge Beta");
        int sBridgeKey = abc.constants.addString("bridge");
        int sOk = abc.constants.addString("ok");
        int sFrame = abc.constants.addString("frame");
        int sGetInfo = abc.constants.addString("TAS_getInfo");
        int sGetState = abc.constants.addString("TAS_getState");

        // build tasGetInfo body
        MethodBody bInfo = abc.findBody(tInfo.method_info);
        MethodInfo miInfo = abc.method_info.get(tInfo.method_info);
        miInfo.ret_type = 0; miInfo.param_types = new int[0];
        miInfo.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION; miInfo.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS; miInfo.flags &= ~MethodInfo.FLAG_NEED_REST;
        AVM2Code ci = new AVM2Code(); ci.code = new ArrayList<AVM2Instruction>();
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sName}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sBridge}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.NewObject, new int[]{1}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnValue, new int[]{}));
        bInfo.max_stack=2; bInfo.max_regs=Math.max(bInfo.max_regs,1); bInfo.init_scope_depth=8; bInfo.max_scope_depth=9; bInfo.exceptions=new ABCException[0];
        bInfo.setCode(ci); bInfo.setModified();
        System.out.println("Repurposed quitGame -> tasGetInfo");

        // build tasGetState body
        MethodBody bState = abc.findBody(tState.method_info);
        MethodInfo miState = abc.method_info.get(tState.method_info);
        miState.ret_type = 0; miState.param_types = new int[0];
        miState.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION; miState.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS; miState.flags &= ~MethodInfo.FLAG_NEED_REST;
        AVM2Code cs = new AVM2Code(); cs.code = new ArrayList<AVM2Instruction>();
        cs.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        cs.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
        cs.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sName}));
        cs.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sBridge}));
        cs.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sBridgeKey}));
        cs.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sOk}));
        cs.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sFrame}));
        cs.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{0}));
        cs.code.add(new AVM2Instruction(0, AVM2Instructions.NewObject, new int[]{3}));
        cs.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnValue, new int[]{}));
        bState.max_stack=2; bState.max_regs=Math.max(bState.max_regs,1); bState.init_scope_depth=8; bState.max_scope_depth=9; bState.exceptions=new ABCException[0];
        bState.setCode(cs); bState.setModified();
        System.out.println("Repurposed showOptionsMenu -> tasGetState");

        // Hook giveUpOnSteam to register callbacks
        boolean found=false;
        for(int ci2=0;ci2<abc.class_info.size();ci2++){
            InstanceInfo ii=abc.instance_info.get(ci2);
            List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci2).static_traits.traits); lists.addAll(ii.instance_traits.traits);
            for(Trait t: lists){
                String n=mn(abc,t.name_index);
                if(!"giveUpOnSteam".equals(n)) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info);
                AVM2Code code = body.getCode();
                int insertPos = (code.code.size()>=2 && code.code.get(0).definition.instructionCode==AVM2Instructions.GetLocal0 && code.code.get(1).definition.instructionCode==AVM2Instructions.PushScope) ? 2 : 0;
                List<AVM2Instruction> ins = new ArrayList<AVM2Instruction>();
                ins.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sGetInfo}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{tInfo.name_index}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{addCbMn, 2}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sGetState}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{tState.name_index}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{addCbMn, 2}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{}));
                for(int k=0;k<ins.size();k++) code.insertInstruction(insertPos+k, ins.get(k), body);
                AVM2Instruction jumpIns = code.code.get(insertPos+10);
                AVM2Instruction popIns = code.code.get(insertPos+11);
                AVM2Instruction afterPop = code.code.get(insertPos+12);
                long jumpEnd = jumpIns.getAddress() + 4;
                jumpIns.operands[0] = (int)(afterPop.getAddress() - jumpEnd);
                ABCException ex = new ABCException();
                ex.start = (int) code.code.get(insertPos).getAddress();
                ex.end = (int) code.code.get(insertPos+10).getAddress();
                ex.target = (int) popIns.getAddress();
                ex.type_index = 0; ex.name_index = 0;
                List<ABCException> exList = new ArrayList<ABCException>();
                if (body.exceptions != null) for (ABCException e2 : body.exceptions) exList.add(e2);
                exList.add(ex); body.exceptions = exList.toArray(new ABCException[0]);
                if (body.max_stack < 4) body.max_stack = 4;
                body.max_scope_depth = Math.max(body.max_scope_depth, body.init_scope_depth+2);
                body.setCode(code); body.setModified();
                System.out.println("Hooked giveUpOnSteam to register bridge"); found=true;
            }
        }
        if(!found) throw new RuntimeException("giveUpOnSteam not found");

        Object tag=swf.getAbcList().get(0);
        if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
        else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}
