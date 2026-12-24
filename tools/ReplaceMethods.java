import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.ScriptPack;
import com.jpexs.decompiler.flash.abc.avm2.AVM2Code;
import com.jpexs.decompiler.flash.abc.avm2.parser.pcode.ASM3Parser;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import java.io.*;
import java.nio.file.*;
import java.util.*;

public class ReplaceMethods {
    static String traitName(ABC abc, Trait t) {
        try { Multiname m = abc.constants.getMultiname(t.name_index); int si=m.name_index; if(si<=0||si>=abc.constants.getStringCount()) return ""; return abc.constants.getString(si); } catch(Exception e){return "";}
    }

    // Extract method body pcode blocks from a full-class pcode file.
    // Returns map: traitName -> pcode text (the "body ... end ; body" block content)
    static Map<String, String> extractMethodBlocks(String pcode) {
        Map<String, String> map = new LinkedHashMap<String, String>();
        String[] lines = pcode.split("\n");
        String currentName = null;
        StringBuilder current = null;
        boolean inTrait = false;
        boolean inBody = false;
        int bodyDepth = 0;
        for (int i = 0; i < lines.length; i++) {
            String line = lines[i];
            String trimmed = line.trim();

            if (!inTrait) {
                if (trimmed.startsWith("trait method ") || trimmed.startsWith("trait getter ") || trimmed.startsWith("trait setter ")) {
                    String name = extractQNameName(trimmed);
                    if (name != null) {
                        currentName = name;
                        current = new StringBuilder();
                        inTrait = true;
                        inBody = false;
                        bodyDepth = 0;
                    }
                }
                continue;
            }

            // inside trait
            if (!inBody) {
                if (trimmed.equals("body")) {
                    inBody = true;
                    bodyDepth = 1;
                    current.append(line).append("\n");
                }
                // if trait ends without body (shouldn't happen for methods)
                if (trimmed.equals("end ; trait")) {
                    inTrait = false; currentName = null; current = null; inBody = false;
                }
                continue;
            }

            // inside body
            current.append(line).append("\n");
            // track nested blocks that have matching end ; xxx
            if (trimmed.equals("code") || trimmed.equals("body") || trimmed.startsWith("exception") || trimmed.equals("trait")) {
                bodyDepth++;
            }
            if (trimmed.startsWith("end ;")) {
                bodyDepth--;
                if (bodyDepth <= 0) {
                    // end of body
                    // We captured up to "end ; body" (included). That's good.
                    map.put(currentName, current.toString());
                    inTrait = false;
                    inBody = false;
                    currentName = null;
                    current = null;
                }
            }
        }
        return map;
    }

    static String extractQNameName(String s) {
        int idx = s.lastIndexOf(",\"");
        if (idx < 0) return null;
        int end = s.indexOf("\")", idx);
        if (end < 0) end = s.indexOf("\"", idx+2);
        if (end < 0) return null;
        return s.substring(idx+2, end);
    }

    public static void main(String[] args) throws Exception {
        if (args.length < 4) {
            System.err.println("Usage: ReplaceMethods <target.swf> <patched.pcode> <out.swf> <methodName|ALL_TAS> [moreNames...]");
            System.exit(2);
        }
        String targetPath = args[0];
        String pcodePath = args[1];
        String outPath = args[2];
        List<String> requested = new ArrayList<String>();
        for (int i=3;i<args.length;i++) requested.add(args[i]);

        String pcode = new String(Files.readAllBytes(Paths.get(pcodePath)), "UTF-8");
        System.out.println("Pcode size: " + pcode.length());
        Map<String,String> blocks = extractMethodBlocks(pcode);
        System.out.println("Extracted method blocks: " + blocks.size());
        // debug: show a few
        int c=0; for(String k: blocks.keySet()){ System.out.println("  has: "+k); if(++c>=10) break; }

        SWF swf; try(FileInputStream fis=new FileInputStream(targetPath)){ swf=new SWF(fis,false);} 
        ABC abc=swf.getAbcList().get(0).getABC();
        TraitClass main=null;
        for (ScriptPack sp : swf.getScriptPacksByClassNames(Arrays.asList("src.Main"))) {
            Trait t=sp.getPublicTrait(); if(t instanceof TraitClass){ main=(TraitClass)t; break; }
        }
        if(main==null) throw new RuntimeException("Main not found");
        ClassInfo ci=abc.class_info.get(main.class_info);
        InstanceInfo ii=abc.instance_info.get(main.class_info);

        boolean allTas = requested.contains("ALL_TAS");
        Set<String> want = new HashSet<String>(requested);

        int replaced = 0;
        int failed = 0;
        List<Trait> allTraits = new ArrayList<Trait>();
        for (Trait t: ci.static_traits.traits) allTraits.add(t);
        for (Trait t: ii.instance_traits.traits) allTraits.add(t);

        for (Trait tr : allTraits) {
            String name = traitName(abc, tr);
            if (!(tr instanceof TraitMethodGetterSetter)) continue;
            boolean isTas = name.startsWith("tas") || name.startsWith("TAS_");
            boolean doIt = want.contains(name) || (allTas && isTas);
            if (!doIt) continue;

            String block = blocks.get(name);
            if (block == null) {
                System.out.println("NO PCODE BLOCK for " + name);
                failed++;
                continue;
            }
            TraitMethodGetterSetter tm = (TraitMethodGetterSetter) tr;
            MethodBody body = abc.findBody(tm.method_info);
            MethodInfo mi = abc.method_info.get(tm.method_info);
            if (body == null || mi == null) {
                System.out.println("NO BODY/MI for " + name);
                failed++;
                continue;
            }
            try {
                AVM2Code code = ASM3Parser.parse(abc, new StringReader(block), tr, body, mi);
                body.setCode(code);
                replaced++;
                System.out.println("OK " + name);
            } catch (Throwable e) {
                String msg = String.valueOf(e);
                if (msg.length() > 300) msg = msg.substring(0,300);
                System.out.println("FAIL " + name + " : " + msg);
                failed++;
            }
        }

        System.out.println("Replaced=" + replaced + " Failed=" + failed);
        try(FileOutputStream fos=new FileOutputStream(outPath)){ swf.saveTo(fos); }
        System.out.println("Saved " + outPath);
    }
}
