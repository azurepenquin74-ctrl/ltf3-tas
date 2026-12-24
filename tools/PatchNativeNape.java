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

public class PatchNativeNape {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    static String qn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; String ns=""; if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) ns=abc.constants.getString(ni);} return ns+":"+n; }catch(Exception e){return "?";} }
    static int findMnQ(ABC abc,String ns,String name){
        for(int i=1;i<abc.constants.getMultinameCount();i++){
            Multiname m=abc.constants.getMultiname(i); if(m==null) continue;
            if(m.kind!=Multiname.QNAME && m.kind!=Multiname.QNAMEA) continue;
            if(!name.equals(mn(abc,i))) continue;
            String nsn="";
            try{ if(m.namespace_index>0){int ni=abc.constants.getNamespace(m.namespace_index).name_index; if(ni>0) nsn=abc.constants.getString(ni);} }catch(Exception e){}
            if(ns.equals(nsn)) return i;
        }
        return -1;
    }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            if(!qn(abc,ii.name_index).contains("PhysicsEngine")) continue;
            List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
            // Pull the exact Space.step operand from tickWithSteps, and the
            // PhysicsEngine field/tick operands from the original tick body.
            int stepFromClass=-1;
            for(Trait st: ii.instance_traits.traits){
                if(!"tickWithSteps".equals(mn(abc,st.name_index)) || !(st instanceof TraitMethodGetterSetter)) continue;
                MethodBody sb=abc.findBody(((TraitMethodGetterSetter)st).method_info);
                if(sb==null) continue;
                for(AVM2Instruction si: sb.getCode().code){
                    if(si.definition.instructionName.equals("callpropvoid") && si.operands!=null && si.operands.length>0){ stepFromClass=si.operands[0]; break; }
                }
            }
            for(Trait t: lists){
                String n=mn(abc,t.name_index);
                if(!"tick".equals(n)) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)t; MethodBody body=abc.findBody(tm.method_info); MethodInfo mi=abc.method_info.get(tm.method_info);
                if(body==null||mi==null) continue;
                // Only patch PhysicsEngine.tick (params=1)
                if(mi.param_types.length != 1) continue;
                int spaceMn=-1, compMn=-1, tickMn=-1;
                for(AVM2Instruction oi: body.getCode().code){
                    String op=oi.definition.instructionName;
                    if(op.equals("getproperty") && oi.operands!=null && oi.operands.length>0){
                        if(spaceMn<0) spaceMn=oi.operands[0];
                        else if(compMn<0) compMn=oi.operands[0];
                    } else if(op.equals("callpropvoid") && oi.operands!=null && oi.operands.length>0){
                        tickMn=oi.operands[0]; // last callpropvoid in PhysicsEngine.tick is _compositeNode.tick
                    }
                }
                int stepMn=stepFromClass>=0?stepFromClass:findMnQ(abc,"","step");
                if(spaceMn<0||compMn<0||stepMn<0||tickMn<0) throw new RuntimeException("missing PhysicsEngine operands space="+spaceMn+" comp="+compMn+" step="+stepMn+" tick="+tickMn);

                AVM2Code code = new AVM2Code(); code.code = new ArrayList<AVM2Instruction>();
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushScope, new int[]{}));
                // this._space.step(dt/60)
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{spaceMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal1, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.PushByte, new int[]{60}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.Divide, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{stepMn, 1})); // step
                // this._compositeNode.tick(dt)
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetProperty, new int[]{compMn}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal1, new int[]{}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.CallPropVoid, new int[]{tickMn, 1}));
                code.code.add(new AVM2Instruction(0, AVM2Instructions.ReturnVoid, new int[]{}));

                body.max_stack = 3; body.max_regs = 2;
                body.init_scope_depth = body.init_scope_depth; // keep
                // keep max_scope_depth
                body.traits = body.traits != null ? body.traits : new Traits();
                body.exceptions = new ABCException[0];
                body.setCode(code);
                body.setModified();
                mi.flags &= ~MethodInfo.FLAG_NEED_ACTIVATION; mi.flags &= ~MethodInfo.FLAG_NEED_ARGUMENTS; mi.flags &= ~MethodInfo.FLAG_NEED_REST;
                System.out.println("Patched PhysicsEngine.tick to use normal Nape space.step");
                found=true;
            }
        }
        if(!found) throw new RuntimeException("tick not found");
        Object tag=swf.getAbcList().get(0);
        if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
        else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}
