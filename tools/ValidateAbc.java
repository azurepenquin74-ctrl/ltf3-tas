import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.types.MethodBody;
import com.jpexs.decompiler.flash.abc.types.MethodInfo;
import java.io.FileInputStream;

public class ValidateAbc {
    public static void main(String[] args) throws Exception {
        SWF swf;
        try (FileInputStream fis = new FileInputStream(args[0])) { swf = new SWF(fis, false); }
        ABC abc = swf.getAbcList().get(0).getABC();
        int bodies = abc.bodies.size();
        int bad = 0;
        for (int i = 0; i < bodies; i++) {
            MethodBody body = abc.bodies.get(i);
            try {
                AVM2Code code = body.getCode();
                int n = code.code.size();
                for (int j = 0; j < n; j++) {
                    code.code.get(j);
                }
                // check exception ranges
                if (body.exceptions != null) {
                    long codeLen = body.getCodeBytes() != null ? body.getCodeBytes().length : -1;
                    for (int e = 0; e < body.exceptions.length; e++) {
                        com.jpexs.decompiler.flash.abc.types.ABCException ex = body.exceptions[e];
                        if (ex.start < 0 || ex.end < 0 || ex.target < 0) {
                            bad++; if (bad<=20) System.out.println("NEG ex body#"+i+" mi="+body.method_info+" s="+ex.start+" e="+ex.end+" t="+ex.target);
                        }
                        if (codeLen >= 0 && (ex.start > codeLen || ex.end > codeLen || ex.target > codeLen)) {
                            bad++; if (bad<=20) System.out.println("OOB ex body#"+i+" mi="+body.method_info+" s="+ex.start+" e="+ex.end+" t="+ex.target+" codeLen="+codeLen);
                        }
                    }
                }
            } catch (Throwable t) {
                bad++;
                if (bad <= 20) {
                    System.out.println("BAD body#" + i + " method_info=" + body.method_info + " err=" + t);
                }
            }
        }
        System.out.println("bodies=" + bodies + " bad=" + bad);
        // Also validate method_info indices
        int badMi = 0;
        for (int i = 0; i < abc.method_info.size(); i++) {
            try {
                MethodInfo mi = abc.method_info.get(i);
                // touch param types
                if (mi.param_types != null) {
                    for (int p : mi.param_types) {
                        if (p < 0 || p >= abc.constants.getMultinameCount()) {
                            badMi++;
                            if (badMi <= 10) System.out.println("BAD mi#"+i+" param type="+p+" maxMn="+abc.constants.getMultinameCount());
                        }
                    }
                }
                if (mi.ret_type < 0 || mi.ret_type >= abc.constants.getMultinameCount()) {
                    badMi++;
                    if (badMi <= 10) System.out.println("BAD mi#"+i+" ret="+mi.ret_type);
                }
            } catch (Throwable t) {
                badMi++;
                if (badMi <= 10) System.out.println("BAD mi#"+i+" err="+t);
            }
        }
        System.out.println("method_info=" + abc.method_info.size() + " badMi=" + badMi);
    }
}
