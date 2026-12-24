import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import java.io.FileInputStream;
import java.util.*;

public class ProbeMerge {
    public static void main(String[] args) throws Exception {
        SWF beta; try (FileInputStream fis = new FileInputStream(args[0])) { beta = new SWF(fis, false); }
        SWF stable; try (FileInputStream fis = new FileInputStream(args[1])) { stable = new SWF(fis, false); }
        ABC betaAbc = beta.getAbcList().get(0).getABC();
        ABC stableAbc = stable.getAbcList().get(0).getABC();

        List<Map<Integer,Integer>> maps = new ArrayList<Map<Integer,Integer>>();
        for (int i=0;i<15;i++) maps.add(new HashMap<Integer,Integer>());
        betaAbc.mergeABC(stableAbc,
            maps.get(0), maps.get(1), maps.get(2), maps.get(3),
            maps.get(4), maps.get(5), maps.get(6), maps.get(7),
            maps.get(8), maps.get(9), maps.get(10), maps.get(11),
            maps.get(12), maps.get(13), maps.get(14));

        int old = Integer.parseInt(args.length > 2 ? args[2] : "13169");
        for (int i=0;i<15;i++) {
            Integer v = maps.get(i).get(old);
            if (v != null) System.out.println("map"+i+" maps "+old+" -> "+v);
        }
        // also show map sizes
        for (int i=0;i<15;i++) System.out.println("map"+i+" size="+maps.get(i).size());
    }
}
