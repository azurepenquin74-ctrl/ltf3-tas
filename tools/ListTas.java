import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.ScriptPack;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.*;
import java.util.*;

public class ListTas {
    static String mn(ABC abc,int idx){ try{ Multiname m=abc.constants.getMultiname(idx); if(m==null) return "<null-multi#"+idx+">"; int si=m.name_index; String n=(si>0&&si<abc.constants.getStringCount())?abc.constants.getString(si):"<si="+si+">"; return n; }catch(Exception e){return "<err:"+e+">";} }
    public static void main(String[]a)throws Exception{
        SWF swf; try(FileInputStream f=new FileInputStream(a[0])){swf=new SWF(f,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        for(ScriptPack sp: swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))){
            Trait t=sp.getPublicTrait(); if(!(t instanceof TraitClass)) continue;
            TraitClass tc=(TraitClass)t; ClassInfo ci=abc.class_info.get(tc.class_info);
            int c=0; int total=ci.static_traits.traits.size();
            for(int i=0;i<total;i++){
                Trait tr=ci.static_traits.traits.get(i);
                String n=mn(abc,tr.name_index);
                if(n.startsWith("tas")) c++;
                if(i >= total-15) System.out.println("["+i+"] "+n+" name_index="+tr.name_index);
            }
            System.out.println("tas static count="+c+" total static="+total);
        }
    }
}
