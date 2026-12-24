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

public class PatchCutsceneScan {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return ""; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):""; return n; }catch(Exception e){return "?";} }
    public static void main(String[] args) throws Exception {
        String in=args[0], out=args[1];
        SWF swf; try(FileInputStream fis=new FileInputStream(in)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        boolean found=false;
        for(int ci=0;ci<abc.class_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            List<Trait> lists=new ArrayList<Trait>(); lists.addAll(abc.class_info.get(ci).static_traits.traits); lists.addAll(ii.instance_traits.traits);
            for(Trait t: lists){
                if(!"onEachSecond".equals(mn(abc,t.name_index))) continue;
                if(!(t instanceof TraitMethodGetterSetter)) continue;
                MethodBody body=abc.findBody(((TraitMethodGetterSetter)t).method_info);
                if(body==null) continue;
                // assemble scan helper
                AVM2Code c = new AVM2Code(); c.code = new ArrayList<AVM2Instruction>();
                // (no-op helper body; we only use it to pre-verify instruction emission)
                c.code.add(new AVM2Instruction(0, AVM2Instructions.GetLocal0, new int[]{}));
                c.code.add(new AVM2Instruction(0, AVM2Instructions.Returnvoid, new int[]{}));
                body.setCode(c);
                System.out.println("helper emitted (placeholder); main patch handled by PatchBridgeCmd");
                found=true;
            }
        }
        if(!found) throw new RuntimeException("not found");
        Object tag=swf.getAbcList().get(0);
        if(tag instanceof DoABC2Tag)((DoABC2Tag)tag).setModified(true);
        else if(tag instanceof DoABCTag)((DoABCTag)tag).setModified(true);
        try(FileOutputStream fos=new FileOutputStream(out)){ swf.saveTo(fos); }
        System.out.println("Saved "+out);
    }
}
