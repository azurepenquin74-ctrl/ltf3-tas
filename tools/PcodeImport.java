import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ScriptPack;
import com.jpexs.decompiler.flash.importers.AS3ScriptImporter;
import com.jpexs.decompiler.flash.importers.FFDecAs3ScriptReplacer;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

public class PcodeImport {
    public static void main(String[] args) throws Exception {
        if (args.length < 4) {
            System.err.println("Usage: PcodeImport <in.swf> <out.swf> <scriptsFolder> <className> [className2 ...]");
            System.exit(2);
        }
        String inSwf = args[0];
        String outSwf = args[1];
        String scriptsFolder = args[2];
        List<String> classNames = Arrays.asList(Arrays.copyOfRange(args, 3, args.length));

        System.out.println("Opening SWF: " + inSwf);
        SWF swf;
        try (FileInputStream fis = new FileInputStream(inSwf)) {
            swf = new SWF(fis, false);
        }

        System.out.println("Finding script packs: " + classNames);
        List<ScriptPack> packs = swf.getScriptPacksByClassNames(classNames);
        System.out.println("Found packs: " + packs.size());
        for (ScriptPack p : packs) {
            System.out.println(" - " + p.getClassPath().toString());
        }
        if (packs.isEmpty()) {
            System.err.println("No matching script packs found.");
            System.exit(1);
        }

        // try false for pcode mode
        FFDecAs3ScriptReplacer replacer = new FFDecAs3ScriptReplacer(false);
        AS3ScriptImporter importer = new AS3ScriptImporter();
        System.out.println("Importing pcode from: " + scriptsFolder);
        List<SWF> dependencies = new ArrayList<SWF>();
        dependencies.add(swf);
        int count = importer.importScripts(replacer, scriptsFolder, packs, dependencies);
        System.out.println("Imported scripts: " + count);

        System.out.println("Saving SWF: " + outSwf);
        try (FileOutputStream fos = new FileOutputStream(outSwf)) {
            swf.saveTo(fos);
        }
        System.out.println("Done. Size: " + new File(outSwf).length());
    }
}
