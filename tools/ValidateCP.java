import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.FileInputStream;

public class ValidateCP {
    static int bad=0;
    static void chk(boolean ok, String msg){ if(!ok){ bad++; if(bad<=60) System.out.println("BAD: "+msg); } }
    public static void main(String[] args) throws Exception {
        SWF swf; try(FileInputStream f=new FileInputStream(args[0])){ swf=new SWF(f,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        var c=abc.constants;
        int sc=c.getStringCount(), nc=c.getNamespaceCount(), nsc=c.getNamespaceSetCount(), mc=c.getMultinameCount();
        int ic=c.getIntCount(), uc=c.getUIntCount(), dc=c.getDoubleCount();
        System.out.println("strings="+sc+" ns="+nc+" nsset="+nsc+" multi="+mc+" int="+ic+" uint="+uc+" dbl="+dc);
        for(int i=1;i<nc;i++){
            Namespace ns=c.getNamespace(i);
            chk(ns.name_index>=0 && ns.name_index<sc, "ns#"+i+" name_index="+ns.name_index+" >= "+sc);
        }
        for(int i=1;i<nsc;i++){
            NamespaceSet nss=c.getNamespaceSet(i);
            if(nss.namespaces!=null) for(int j=0;j<nss.namespaces.length;j++) chk(nss.namespaces[j]>=0 && nss.namespaces[j]<nc, "nsset#"+i+"["+j+"]="+nss.namespaces[j]+" >= "+nc);
        }
        for(int i=1;i<mc;i++){
            Multiname m=c.getMultiname(i);
            if(m==null){ chk(false,"multi#"+i+" is null"); continue; }
            chk(m.name_index>=0 && m.name_index<sc, "multi#"+i+" kind="+m.kind+" name_index="+m.name_index+" >= "+sc);
            if(m.kind==Multiname.QNAME||m.kind==Multiname.QNAMEA){
                chk(m.namespace_index>=0 && m.namespace_index<nc, "multi#"+i+" qname ns="+m.namespace_index+" >= "+nc);
            } else if(m.kind==Multiname.MULTINAME||m.kind==Multiname.MULTINAMEA){
                chk(m.name_index>=0 && m.name_index<sc, "multi#"+i+" mn name");
                chk(m.namespace_set_index>=0 && m.namespace_set_index<nsc, "multi#"+i+" mn nsset="+m.namespace_set_index+" >= "+nsc);
            } else if(m.kind==Multiname.MULTINAMEL||m.kind==Multiname.MULTINAMELA){
                chk(m.namespace_set_index>=0 && m.namespace_set_index<nsc, "multi#"+i+" mnl nsset="+m.namespace_set_index+" >= "+nsc);
            } else if(m.kind==Multiname.RTQNAME||m.kind==Multiname.RTQNAMEA){
                // only name_index
            } else if(m.kind==Multiname.RTQNAMEL||m.kind==Multiname.RTQNAMELA){
                // no indices
            } else if(m.kind==Multiname.TYPENAME){
                chk(m.qname_index>=0 && m.qname_index<mc, "multi#"+i+" typename qname="+m.qname_index+" >= "+mc);
                if(m.params!=null) for(int p: m.params) chk(p>=0 && p<mc, "multi#"+i+" typename param="+p+" >= "+mc);
            }
        }
        int miCount=abc.method_info.size();
        for(int i=0;i<miCount;i++){
            MethodInfo mi=abc.method_info.get(i);
            chk(mi.name_index>=0 && mi.name_index<sc, "mi#"+i+" name="+mi.name_index+" >= "+sc);
            chk(mi.ret_type>=0 && mi.ret_type<mc, "mi#"+i+" ret="+mi.ret_type+" >= "+mc);
            if(mi.param_types!=null) for(int j=0;j<mi.param_types.length;j++) chk(mi.param_types[j]>=0 && mi.param_types[j]<mc, "mi#"+i+" param["+j+"]="+mi.param_types[j]+" >= "+mc);
        }
        // bodies
        for(int i=0;i<abc.bodies.size();i++){
            MethodBody b=abc.bodies.get(i);
            chk(b.method_info>=0 && b.method_info<miCount, "body#"+i+" method_info="+b.method_info+" >= "+miCount);
            if(b.exceptions!=null) for(int e=0;e<b.exceptions.length;e++){
                ABCException ex=b.exceptions[e];
                chk(ex.type_index>=0 && ex.type_index<mc, "body#"+i+" ex#"+e+" type="+ex.type_index+" >= "+mc);
                chk(ex.name_index>=0 && ex.name_index<mc, "body#"+i+" ex#"+e+" name="+ex.name_index+" >= "+mc);
            }
        }
        // traits
        for(int ci=0;ci<abc.instance_info.size();ci++){
            InstanceInfo ii=abc.instance_info.get(ci);
            chk(ii.name_index>=0 && ii.name_index<mc, "inst#"+ci+" name="+ii.name_index);
            chk(ii.super_index>=0 && ii.super_index<mc, "inst#"+ci+" super="+ii.super_index);
            if(ii.interfaces!=null) for(int j=0;j<ii.interfaces.length;j++) chk(ii.interfaces[j]>=0 && ii.interfaces[j]<mc, "inst#"+ci+" iface["+j+"]="+ii.interfaces[j]);
            validateTraits(abc, ii.instance_traits, "inst#"+ci, mc, miCount, sc);
        }
        for(int ci=0;ci<abc.class_info.size();ci++){
            ClassInfo ci2=abc.class_info.get(ci);
            chk(ci2.cinit_index>=0 && ci2.cinit_index<miCount, "class#"+ci+" cinit="+ci2.cinit_index);
            validateTraits(abc, ci2.static_traits, "class#"+ci, mc, miCount, sc);
        }
        for(int si=0;si<abc.script_info.size();si++){
            ScriptInfo s=abc.script_info.get(si);
            chk(s.init_index>=0 && s.init_index<miCount, "script#"+si+" init="+s.init_index);
            validateTraits(abc, s.traits, "script#"+si, mc, miCount, sc);
        }
        for(int bi=0;bi<abc.bodies.size();bi++){
            MethodBody b=abc.bodies.get(bi);
            validateTraits(abc, b.traits, "body#"+bi, mc, miCount, sc);
        }
        System.out.println("TOTAL BAD="+bad);
    }
    static void validateTraits(ABC abc, Traits t, String ctx, int mc,int miCount,int sc){
        if(t==null) return;
        for(int i=0;i<t.traits.size();i++){
            Trait tr=t.traits.get(i);
            chk(tr.name_index>=0 && tr.name_index<mc, ctx+" trait#"+i+" name="+tr.name_index+" >= "+mc);
            if(tr instanceof TraitSlotConst){
                TraitSlotConst ts=(TraitSlotConst)tr;
                chk(ts.type_index>=0 && ts.type_index<mc, ctx+" slot#"+i+" type="+ts.type_index);
            }
            if(tr instanceof TraitMethodGetterSetter){
                TraitMethodGetterSetter tm=(TraitMethodGetterSetter)tr;
                chk(tm.method_info>=0 && tm.method_info<miCount, ctx+" meth#"+i+" method_info="+tm.method_info+" >= "+miCount);
            }
            if(tr instanceof TraitFunction){
                TraitFunction tf=(TraitFunction)tr;
                chk(tf.method_info>=0 && tf.method_info<miCount, ctx+" func#"+i+" method_info="+tf.method_info);
            }
            if(tr instanceof TraitClass){
                TraitClass tc=(TraitClass)tr;
                chk(tc.class_info>=0 && tc.class_info<abc.class_info.size(), ctx+" classTrait#"+i+" class_info="+tc.class_info);
            }
        }
    }
}
