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

public class PatchPostStateMinimal {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static int findQName(ABC abc, String name){
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            if(m.kind!=Multiname.QNAME && m.kind!=Multiname.QNAMEA) continue;
            try{ int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):"";
                if(name.equals(n)) return i; }catch(Exception e){}
        }
        return -1;
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();

        int urlStr = abc.constants.addString("http://127.0.0.1:8788/api/tas/state?cid=default&t=1");
        int postStr = -1;
        int jsonStr = abc.constants.addString("{\"ok\":1,\"bridge\":\"minimal\"}");
        int contentTypeStr = -1;
        // find existing strings
        for(int i=1;i<abc.constants.getStringCount();i++){
            String s=abc.constants.getString(i);
            if("POST".equals(s)) postStr=i;
            if("application/json".equals(s)) contentTypeStr=i;
        }
        if(postStr<0) postStr = abc.constants.addString("POST");
        if(contentTypeStr<0) contentTypeStr = abc.constants.addString("application/json");

        int urlLoaderMn = -1, urlRequestMn = -1;
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            if(m.kind!=Multiname.QNAME && m.kind!=Multiname.QNAMEA) continue;
            try{
                int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):"";
                String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);}
                if("URLLoader".equals(n) && "flash.net".equals(ns)) urlLoaderMn=i;
                if("URLRequest".equals(n) && "flash.net".equals(ns)) urlRequestMn=i;
            }catch(Exception e){}
        }
        if(urlLoaderMn<0 || urlRequestMn<0) throw new RuntimeException("URLLoader/URLRequest multiname not found: "+urlLoaderMn+" "+urlRequestMn);

        // property multinames (empty ns qname preferred)
        int methodMn = -1, dataMn = -1, contentTypeMn = -1, loadMn = -1;
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            if(m.kind!=Multiname.QNAME && m.kind!=Multiname.QNAMEA) continue;
            try{
                int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):"";
                String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);}
                if(ns.isEmpty() && "method".equals(n)) methodMn=i;
                if(ns.isEmpty() && "data".equals(n)) dataMn=i;
                if(ns.isEmpty() && "contentType".equals(n)) contentTypeMn=i;
                if(ns.isEmpty() && "load".equals(n)) loadMn=i;
            }catch(Exception e){}
        }
        System.out.println("urlLoader="+urlLoaderMn+" urlRequest="+urlRequestMn+" method="+methodMn+" data="+dataMn+" contentType="+contentTypeMn+" load="+loadMn);
        if(methodMn<0||dataMn<0||contentTypeMn<0||loadMn<0) throw new RuntimeException("missing prop multiname");

        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            List<Trait> lists = new ArrayList<Trait>();
            lists.addAll(abc.class_info.get(ci).static_traits.traits);
            lists.addAll(ii.instance_traits.traits);
            for(Trait t: lists){
                String n=mn(abc,t.name_index);
                if(!"tasPostState".equals(n)) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t;
                MethodBody body=abc.findBody(tm.method_info);
                MethodInfo mi=abc.method_info.get(tm.method_info);
                if(body==null||mi==null) continue;
                AVM2Code code = new AVM2Code();
                code.code = new ArrayList<AVM2Instruction>();
                // getlocal0; pushscope
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                // var l = new URLLoader()
                code.code.add(new AVM2Instruction(0, AVM2Instructions.FindPropertyStrict, new int[]{urlLoaderMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ConstructProp, new int[]{urlLoaderMn, 0}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetLocal1, new int[]{}));
                // var r = new URLRequest(url)
                code.code.add(new AVM2Instruction(0, AVM2Instructions.FindPropertyStrict, new int[]{urlRequestMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{urlStr}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ConstructProp, new int[]{urlRequestMn, 1}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetLocal2, new int[]{}));
                // r.method = "POST"
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{postStr}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{methodMn}));
                // r.data = json
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{jsonStr}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{dataMn}));
                // r.contentType = "application/json"
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushString, new int[]{contentTypeStr}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.SetProperty, new int[]{contentTypeMn}));
                // l.load(r)
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal1, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal2, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{loadMn, 1}));
                // return
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));

                body.max_stack = 3; body.max_regs = Math.max(body.max_regs, 3);
                body.max_scope_depth = Math.max(body.max_scope_depth, body.init_scope_depth+1);
                body.exceptions = new ABCException[0];
                mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION;
                mi.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS;
                mi.flags &= ~MethodInfo.FLAG_NEED_REST;
                body.setCode(code); body.setModified();
                System.out.println("Patched tasPostState minimal");
                found=true;
            }
        }
        if(!found) throw new RuntimeException("tasPostState not found");
        Object tag=swf.getAbcList().get(0);
        if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
        else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}
