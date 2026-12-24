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

public class PatchBridgeHttpMinimalSafe {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static String nsOf(ABC abc, Multiname m){ try{ if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) return abc.constants.getString(ni);} }catch(Exception e){} return ""; }
    static int findQ(ABC abc,String ns,String name){
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            if(m.kind!=Multiname.QNAME && m.kind!=Multiname.QNAMEA) continue;
            if(name.equals(mn(abc,i)) && ns.equals(nsOf(abc,m))) return i;
        }
        return -1;
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        int logClassMn=findQ(abc,"lbg.debug","Log");
        int logMn=findQ(abc,"","log");
        int steamTimerMn=findQ(abc,"","steamInitTimer");
        int timerEventMn=findQ(abc,"flash.events","TimerEvent");
        int timerConstMn=findQ(abc,"","TIMER");
        int onSteamTimerMn=findQ(abc,"","onSteamInitTimer");
        int removeListenerMn=findQ(abc,"","removeEventListener");
        int resetMn=findQ(abc,"","reset");
        int mainClassMn=findQ(abc,"src","Main");
        int instanceMn=findQ(abc,"","instance");
        int initSystem2Mn=findQ(abc,"","initSystem2");
        int launchErrStr=abc.constants.addString("Launch ERROR -> giveUpOnSteam()");
        if(logClassMn<0||logMn<0||steamTimerMn<0||timerEventMn<0||timerConstMn<0||onSteamTimerMn<0||removeListenerMn<0||resetMn<0||mainClassMn<0||instanceMn<0||initSystem2Mn<0)
            throw new RuntimeException("missing giveUpOnSteam tail multiname");
        int urlStr = -1, bodyStr = -1, postStr = -1;
        for(int i=1;i<abc.constants.getStringCount();i++){
            String s=abc.constants.getString(i);
            if("data".equals(s)) urlStr=i;
            if("1".equals(s) && bodyStr<0) bodyStr=i;
            if("POST".equals(s)) postStr=i;
        }
        int urlLoaderMn=-1,urlRequestMn=-1,methodMn=-1,dataMn=-1,loadMn=-1;
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue; if(m.kind!=Multiname.QNAME&&m.kind!=Multiname.QNAMEA) continue;
            try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} 
                if("URLLoader".equals(n) && "flash.net".equals(ns)) urlLoaderMn=i;
                if("URLRequest".equals(n) && "flash.net".equals(ns)) urlRequestMn=i;
                if(ns.isEmpty() && "method".equals(n)) methodMn=i;
                if(ns.isEmpty() && "data".equals(n)) dataMn=i;
                if(ns.isEmpty() && "load".equals(n)) loadMn=i;
            }catch(Exception e){}
        }
        if(urlStr<0||bodyStr<0||postStr<0||urlLoaderMn<0||urlRequestMn<0||methodMn<0||dataMn<0||loadMn<0)
            throw new RuntimeException("missing constant");

        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
            for(Trait t: lists){
                String n=mn(abc,t.name_index);
                if(!"giveUpOnSteam".equals(n)) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info); MethodInfo mi=abc.method_info.get(tm.method_info);
                if(body==null||mi==null) continue;
                AVM2Code code = new AVM2Code(); code.code = new ArrayList<AVM2Instruction>();
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.FindPropertyStrict, new int[]{urlLoaderMn})); //2
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ConstructProp, new int[]{urlLoaderMn, 0})); //3
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetLocal1, new int[]{})); //4
                code.code.add(new AVM2Instruction(0, AVM2Instructions.FindPropertyStrict, new int[]{urlRequestMn})); //5
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{urlStr})); //6
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ConstructProp, new int[]{urlRequestMn, 1})); //7
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetLocal2, new int[]{})); //8
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); //9
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{postStr})); //10
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{methodMn})); //11
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); //12
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{bodyStr})); //13
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{dataMn})); //14
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal1, new int[]{})); //15
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{})); //16
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{loadMn, 1})); //17
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{1})); //18
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{})); //19
                // original body
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{logClassMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{launchErrStr}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{logMn, 1}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{steamTimerMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{timerEventMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{timerConstMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{onSteamTimerMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{removeListenerMn, 2}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{steamTimerMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{resetMn, 0}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLex, new int[]{mainClassMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{instanceMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{initSystem2Mn, 0}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));

                body.max_stack = 3; body.max_regs = 3;
                body.init_scope_depth = 3; body.max_scope_depth = 4;
                body.traits = body.traits != null ? body.traits : new Traits();
                body.exceptions = new ABCException[0];
                body.setCode(code);
                AVM2Code c2 = body.getCode();
                // Force jump to skip pop (1 byte)
                c2.code.get(18).operands[0] = 1;
                ABCException ex2 = new ABCException();
                ex2.start = (int) c2.code.get(2).getAddress();
                ex2.end = (int) c2.code.get(18).getAddress();
                ex2.target = (int) c2.code.get(19).getAddress();
                ex2.type_index = 0; ex2.name_index = 0;
                body.exceptions = new ABCException[]{ex2};
                body.setCode(c2);
                body.setModified();
                mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION; mi.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS; mi.flags &= ~MethodInfo.FLAG_NEED_REST;
                System.out.println("Patched giveUpOnSteam (safe whole-body)");
                found=true;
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
