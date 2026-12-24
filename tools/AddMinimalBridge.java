import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instructions;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import com.jpexs.decompiler.flash.abc.types.traits.TraitMethodGetterSetter;
import com.jpexs.decompiler.flash.tags.DoABC2Tag;
import com.jpexs.decompiler.flash.tags.DoABCTag;
import java.io.*;
import java.util.*;

public class AddMinimalBridge {
    static int findQName(ABC abc, String ns, String name) {
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) { Multiname m = abc.constants.getMultiname(i); if (m == null) continue; if (m.kind != Multiname.QNAME && m.kind != Multiname.QNAMEA) continue; try { int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue; String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);} if(ns.equals(nsn)) return i; } catch(Exception e){} } return -1; }
    static int findQNameAnyNsEmpty(ABC abc, String name) { int fallback=-1; for(int i=1;i<abc.constants.getMultinameCount();i++){ Multiname m=abc.constants.getMultiname(i); if(m==null) continue; if(m.kind!=Multiname.QNAME&&m.kind!=Multiname.QNAMEA) continue; try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue; String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);} if(nsn.isEmpty()) return i; if(fallback<0) fallback=i; }catch(Exception e){} } return fallback; }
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
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();

        int mainMn = findQName(abc, "src", "Main");
        int eiMn = findQName(abc, "flash.external", "ExternalInterface");
        int addCbMn = findQNameAnyNsEmpty(abc, "addCallback");
        if (addCbMn < 0) addCbMn = addQName(abc, "addCallback", Namespace.KIND_PACKAGE, "");
        if(mainMn<0||eiMn<0||addCbMn<0) throw new RuntimeException("missing base mn main="+mainMn+" ei="+eiMn+" addCb="+addCbMn);

        int sGetInfo = abc.constants.addString("TAS_getInfo");
        int sGetState = abc.constants.addString("TAS_getState");
        int sName = abc.constants.addString("name");
        int sBridge = abc.constants.addString("LTF3 TAS Bridge Beta");
        int sBridgeKey = abc.constants.addString("bridge");
        int sOk = abc.constants.addString("ok");
        int sFrame = abc.constants.addString("frame");

        int mnGetInfo = addQName(abc, "tasGetInfo", Namespace.KIND_PACKAGE, "");
        int mnGetState = addQName(abc, "tasGetState", Namespace.KIND_PACKAGE, "");
        int mnInstall = addQName(abc, "tasInstallBridge", Namespace.KIND_PACKAGE, "");

        int mainClassIdx = -1;
        for(int ci=0; ci<abc.class_info.size(); ci++){
            InstanceInfo ii = abc.instance_info.get(ci);
            if(ii.name_index == mainMn){ mainClassIdx = ci; break; }
        }
        if(mainClassIdx < 0) throw new RuntimeException("Main class not found");

        int retAny = 0;
        MethodInfo miInfo = new MethodInfo();
        miInfo.ret_type = retAny; miInfo.param_types = new int[0]; miInfo.name_index = 0; miInfo.flags = 0;
        int miInfoIdx = abc.addMethodInfo(miInfo);
        MethodBody mbInfo = new MethodBody();
        mbInfo.method_info = miInfoIdx; mbInfo.max_regs = 1; mbInfo.max_stack = 2; mbInfo.init_scope_depth = 8; mbInfo.max_scope_depth = 9;
        mbInfo.exceptions = new ABCException[0]; mbInfo.traits = new Traits();
        AVM2Code ci = new AVM2Code(); ci.code = new ArrayList<AVM2Instruction>();
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sName}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sBridge}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.NewObject, new int[]{1}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnValue, new int[]{}));
        mbInfo.setCode(ci); abc.addMethodBody(mbInfo);

        MethodInfo miState = new MethodInfo();
        miState.ret_type = retAny; miState.param_types = new int[0]; miState.name_index = 0; miState.flags = 0;
        int miStateIdx = abc.addMethodInfo(miState);
        MethodBody mbState = new MethodBody();
        mbState.method_info = miStateIdx; mbState.max_regs = 1; mbState.max_stack = 2; mbState.init_scope_depth = 8; mbState.max_scope_depth = 9;
        mbState.exceptions = new ABCException[0]; mbState.traits = new Traits();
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
        mbState.setCode(cs); abc.addMethodBody(mbState);

        MethodInfo miInst = new MethodInfo();
        miInst.ret_type = 0; miInst.param_types = new int[0]; miInst.name_index = 0; miInst.flags = 0;
        int miInstIdx = abc.addMethodInfo(miInst);
        MethodBody mbInst = new MethodBody();
        mbInst.method_info = miInstIdx; mbInst.max_regs = 1; mbInst.max_stack = 4; mbInst.init_scope_depth = 8; mbInst.max_scope_depth = 9;
        mbInst.exceptions = new ABCException[0]; mbInst.traits = new Traits();
        AVM2Code cin = new AVM2Code(); cin.code = new ArrayList<AVM2Instruction>();
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sGetInfo}));
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn}));
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{mnGetInfo}));
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{addCbMn, 2}));
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sGetState}));
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn}));
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{mnGetState}));
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{addCbMn, 2}));
        cin.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));
        mbInst.setCode(cin); abc.addMethodBody(mbInst);

        Traits staticTraits = abc.class_info.get(mainClassIdx).static_traits;
        TraitMethodGetterSetter tInfo = new TraitMethodGetterSetter();
        tInfo.kindType = Trait.TRAIT_METHOD; tInfo.name_index = mnGetInfo; tInfo.method_info = miInfoIdx; tInfo.disp_id = 0;
        staticTraits.addTrait(tInfo);
        TraitMethodGetterSetter tState = new TraitMethodGetterSetter();
        tState.kindType = Trait.TRAIT_METHOD; tState.name_index = mnGetState; tState.method_info = miStateIdx; tState.disp_id = 0;
        staticTraits.addTrait(tState);
        TraitMethodGetterSetter tInst = new TraitMethodGetterSetter();
        tInst.kindType = Trait.TRAIT_METHOD; tInst.name_index = mnInstall; tInst.method_info = miInstIdx; tInst.disp_id = 0;
        staticTraits.addTrait(tInst);

        abc.refreshMultinameNamespaceSuffixes();
        Object tag = swf.getAbcList().get(0);
        if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
        else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Added minimal bridge methods to Main. Saved "+out);
    }
}
