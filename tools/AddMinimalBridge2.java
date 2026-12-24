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

public class AddMinimalBridge2 {
    static int findQName(ABC abc, String ns, String name) {
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) { Multiname m = abc.constants.getMultiname(i); if (m == null) continue; if (m.kind != Multiname.QNAME && m.kind != Multiname.QNAMEA) continue; try { int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue; String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);} if(ns.equals(nsn)) return i; } catch(Exception e){} } return -1; }
    static int findQNameAnyNsEmpty(ABC abc, String name) { int fallback=-1; for(int i=1;i<abc.constants.getMultinameCount();i++){ Multiname m=abc.constants.getMultiname(i); if(m==null) continue; if(m.kind!=Multiname.QNAME&&m.kind!=Multiname.QNAMEA) continue; try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue; String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);} if(nsn.isEmpty()) return i; if(fallback<0) fallback=i; }catch(Exception e){} } return fallback; }
    static int addQName(ABC abc, String name, int nsKind, String nsName) {
        int nsStr = abc.constants.addString(nsName);
        int nsIdx = abc.constants.addNamespace(nsKind, nsStr);
        Multiname m = new Multiname(); m.kind = Multiname.QNAME; m.name_index = abc.constants.addString(name); m.namespace_index = nsIdx; m.qname_index = 0;
        return abc.constants.addMultiname(m);
    }
    static void setBody(ABC abc, TraitMethodGetterSetter t, AVM2Code code, int maxStack, int maxRegs, int initScope, int maxScope) throws Exception {
        MethodBody body = abc.findBody(t.method_info);
        if (body == null) {
            body = new MethodBody(); body.method_info = t.method_info; body.exceptions = new ABCException[0]; body.traits = new Traits(); abc.addMethodBody(body);
        }
        body.max_stack = maxStack; body.max_regs = maxRegs; body.init_scope_depth = initScope; body.max_scope_depth = maxScope;
        body.exceptions = new ABCException[0]; body.setCode(code); body.setModified();
        MethodInfo mi = abc.method_info.get(t.method_info);
        if (mi != null) { mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION; mi.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS; mi.flags &= ~MethodInfo.FLAG_NEED_REST; }
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        int mainMn = findQName(abc, "src", "Main");
        int eiMn = findQName(abc, "flash.external", "ExternalInterface");
        int addCbMn = findQNameAnyNsEmpty(abc, "addCallback");
        if (addCbMn < 0) addCbMn = addQName(abc, "addCallback", Namespace.KIND_PACKAGE, "");
        if(mainMn<0||eiMn<0) throw new RuntimeException("missing");
        int mainClassIdx = -1;
        for(int ci=0; ci<abc.class_info.size(); ci++){ if(abc.instance_info.get(ci).name_index == mainMn){ mainClassIdx = ci; break; } }
        if(mainClassIdx < 0) throw new RuntimeException("Main not found");

        int sGetInfo = abc.constants.addString("TAS_getInfo");
        int sGetState = abc.constants.addString("TAS_getState");
        int sName = abc.constants.addString("name");
        int sBridge = abc.constants.addString("LTF3 TAS Bridge Beta");
        int sBridgeKey = abc.constants.addString("bridge");
        int sOk = abc.constants.addString("ok");
        int sFrame = abc.constants.addString("frame");

        // Try to use addMethod if available; fallback to manual
        TraitMethodGetterSetter tInfo = abc.addMethod(mainClassIdx, "tasGetInfo", true);
        TraitMethodGetterSetter tState = abc.addMethod(mainClassIdx, "tasGetState", true);
        TraitMethodGetterSetter tInst = abc.addMethod(mainClassIdx, "tasInstallBridge", true);

        int mnGetInfo = tInfo.name_index;
        int mnGetState = tState.name_index;
        int mnInstall = tInst.name_index;

        AVM2Code ci = new AVM2Code(); ci.code = new ArrayList<AVM2Instruction>();
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sName}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sBridge}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.NewObject, new int[]{1}));
        ci.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnValue, new int[]{}));
        setBody(abc, tInfo, ci, 2, 1, 8, 9);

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
        setBody(abc, tState, cs, 2, 1, 8, 9);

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
        setBody(abc, tInst, cin, 4, 1, 8, 9);

        abc.refreshMultinameNamespaceSuffixes();
        Object tag = swf.getAbcList().get(0);
        if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
        else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Added minimal bridge methods. Saved "+out);
    }
}
