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

public class HookGiveUpOnSteamPost {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        int urlStr = abc.constants.addString("http://127.0.0.1:8788/api/tas/state?cid=default&t=1");
        int jsonStr = abc.constants.addString("{\"ok\":1,\"bridge\":\"giveUpOnSteam\"}");
        int postStr = -1, contentTypeStr = -1;
        for(int i=1;i<abc.constants.getStringCount();i++){ String s=abc.constants.getString(i); if("POST".equals(s)) postStr=i; if("application/json".equals(s)) contentTypeStr=i; }
        if(postStr<0) postStr=abc.constants.addString("POST");
        if(contentTypeStr<0) contentTypeStr=abc.constants.addString("application/json");
        int urlLoaderMn=-1,urlRequestMn=-1,methodMn=-1,dataMn=-1,contentTypeMn=-1,loadMn=-1;
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue; if(m.kind!=Multiname.QNAME&&m.kind!=Multiname.QNAMEA) continue;
            try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} 
                if("URLLoader".equals(n) && "flash.net".equals(ns)) urlLoaderMn=i;
                if("URLRequest".equals(n) && "flash.net".equals(ns)) urlRequestMn=i;
                if(ns.isEmpty() && "method".equals(n)) methodMn=i;
                if(ns.isEmpty() && "data".equals(n)) dataMn=i;
                if(ns.isEmpty() && "contentType".equals(n)) contentTypeMn=i;
                if(ns.isEmpty() && "load".equals(n)) loadMn=i;
            }catch(Exception e){}
        }
        System.out.println("ul="+urlLoaderMn+" ur="+urlRequestMn+" m="+methodMn+" d="+dataMn+" ct="+contentTypeMn+" l="+loadMn);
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
                AVM2Code code = body.getCode();
                int insertPos = (code.code.size()>=2 && code.code.get(0).definition.instructionCode==AVM2Instructions.GetLocal0 && code.code.get(1).definition.instructionCode==AVM2Instructions.PushScope) ? 2 : 0;
                List<AVM2Instruction> ins = new ArrayList<AVM2Instruction>();
                ins.add(new AVM2Instruction(0, AVM2Instructions.FindPropertyStrict, new int[]{urlLoaderMn}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.ConstructProp, new int[]{urlLoaderMn, 0}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.SetLocal1, new int[]{}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.FindPropertyStrict, new int[]{urlRequestMn}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{urlStr}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.ConstructProp, new int[]{urlRequestMn, 1}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.SetLocal2, new int[]{}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{postStr}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{methodMn}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{jsonStr}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{dataMn}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{contentTypeStr}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{contentTypeMn}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.GetLocal1, new int[]{}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{loadMn, 1}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.Jump, new int[]{0}));
                ins.add(new AVM2Instruction(0, AVM2Instructions.Pop, new int[]{}));
                for(int k=0;k<ins.size();k++) code.insertInstruction(insertPos+k, ins.get(k), body);
                AVM2Instruction jumpIns = code.code.get(insertPos+19);
                AVM2Instruction popIns = code.code.get(insertPos+20);
                AVM2Instruction afterPop = code.code.get(insertPos+21);
                long jumpEnd = jumpIns.getAddress() + 4;
                jumpIns.operands[0] = (int)(afterPop.getAddress() - jumpEnd);
                ABCException ex = new ABCException();
                ex.start = (int) code.code.get(insertPos).getAddress();
                ex.end = (int) code.code.get(insertPos+19).getAddress();
                ex.target = (int) popIns.getAddress();
                ex.type_index = 0; ex.name_index = 0;
                List<ABCException> exList = new ArrayList<ABCException>();
                if (body.exceptions != null) for (ABCException e2 : body.exceptions) exList.add(e2);
                exList.add(ex); body.exceptions = exList.toArray(new ABCException[0]);
                if (body.max_stack < 3) body.max_stack = 3;
                body.max_regs = Math.max(body.max_regs, 3);
                body.max_scope_depth = Math.max(body.max_scope_depth, body.init_scope_depth+2);
                body.setCode(code); body.setModified();
                System.out.println("Patched giveUpOnSteam POST");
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
