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

public class PatchTasInstallDiag {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static int findQName(ABC abc, String ns, String name) {
        for (int i = 1; i < abc.constants.getMultinameCount(); i++) {
            Multiname m = abc.constants.getMultiname(i); if (m == null) continue;
            if (m.kind != Multiname.QNAME && m.kind != Multiname.QNAMEA) continue;
            try { int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue;
                String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);}
                if(ns.equals(nsn)) return i; } catch(Exception e){} }
        return -1;
    }
    static int findQNameAnyNs(ABC abc, String name) {
        int fallback=-1;
        for (int i=1;i<abc.constants.getMultinameCount();i++){ Multiname m=abc.constants.getMultiname(i); if(m==null) continue; if(m.kind!=Multiname.QNAME&&m.kind!=Multiname.QNAMEA) continue;
            try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; if(!name.equals(n)) continue;
                String nsn=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);}
                if(nsn.isEmpty()) return i; if(fallback<0) fallback=i; }catch(Exception e){} }
        return fallback;
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1]; SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} ABC abc=swf.getAbcList().get(0).getABC();
        int mainMn=findQName(abc,"src","Main");
        int eiMn=findQName(abc,"flash.external","ExternalInterface");
        int addCbMn=findQNameAnyNs(abc,"addCallback");
        int callMn=findQNameAnyNs(abc,"call");
        int tasInstalledMn=findQNameAnyNs(abc,"tasInstalled");
        int tasBuildStateMn=findQNameAnyNs(abc,"tasBuildState");
        int sEval=abc.constants.addString("eval");
        int sMark=abc.constants.addString("window.__TAS_INSTALL_RAN=(window.__TAS_INSTALL_RAN||0)+1;console.log('TAS_INSTALL_RAN')");
        int sGetState=abc.constants.addString("TAS_getState");
        int sGetInfo=abc.constants.addString("TAS_getInfo");
        System.out.println("main="+mainMn+" ei="+eiMn+" addCb="+addCbMn+" call="+callMn+" inst="+tasInstalledMn+" build="+tasBuildStateMn);
        if(mainMn<0||eiMn<0||addCbMn<0||callMn<0||tasInstalledMn<0||tasBuildStateMn<0) throw new RuntimeException("missing");
        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
            for(Trait t: lists){
                String n=mn(abc,t.name_index); if(!"tasInstall".equals(n)) continue; if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info); MethodInfo mi=abc.method_info.get(tm.method_info); if(body==null||mi==null) continue;
                AVM2Code code=new AVM2Code(); code.code=new ArrayList<AVM2Instruction>();
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sEval}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sMark}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{callMn, 2}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushTrue, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{tasInstalledMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sGetState}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{tasBuildStateMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{addCbMn, 2}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{eiMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{sGetInfo}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{tasBuildStateMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{addCbMn, 2}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));
                body.max_stack=4; body.max_regs=Math.max(body.max_regs,1); body.max_scope_depth=Math.max(body.max_scope_depth, body.init_scope_depth+1); body.exceptions=new ABCException[0];
                mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION; mi.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS; mi.flags &= ~MethodInfo.FLAG_NEED_REST;
                body.setCode(code); body.setModified(); System.out.println("Patched tasInstall diag"); found=true;
            }
        }
        if(!found) throw new RuntimeException("tasInstall not found");
        Object tag=swf.getAbcList().get(0); if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true); else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); } System.out.println("Saved "+out);
    }
}
