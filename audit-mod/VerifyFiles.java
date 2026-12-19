package win.cheems.independent;

import java.nio.file.*;
import java.util.*;

import java.io.*;

public final class VerifyFiles {
    public static void main(String[] args) throws Exception {
        Path root=Path.of(args[0]).toRealPath();
        List<String> inputs=Files.readAllLines(root.resolve("files.tsv"));
        Map<String,String> api = new HashMap<>();
        for (String input : inputs) {
            String[] fields = input.split("\t");
            if (fields[2].equals("Fabric API") && fields[5].equals("verified"))
                api.putIfAbsent(fields[0]+"-"+fields[1],fields[4]);
        }
        try (PrintWriter out = new PrintWriter(Files.newBufferedWriter(root.resolve("imports.tsv")))) {
            out.println("game\tloader\ttitle\tfile\tsha512\tdownload\tresult");
            for (String row:inputs) {
                String[] val=row.split("\t");
                if (!val[5].equals("verified")) {out.println(row+"\tSKIP");continue;}
                String game=val[0],loader=val[1];
                if (ModLibrary.entry(game,loader)<=0) throw new AssertionError("Unbound "+game+" "+loader);
                Path file=root.resolve("mod-cache").resolve(val[4]+".jar");
                Map<String,Object> spec=Map.of("game",game,"loader",loader,"files",List.of(file.toString()));
                Path target=ModLibrary.prepareInstanceMods(root.toFile(),game,loader).toPath().resolve(file.getFileName());
                if(Files.exists(target))throw new AssertionError("Expected clean case");
                try {
                    if (!ModLibrary.handle(root.toFile(),"import",spec).equals(1))throw new AssertionError("Not added");
                    if(Files.mismatch(file,target)!=-1)throw new AssertionError("Different after import");
                    Map<String,Object> toggle=Map.of("game",game,"name",loader+"/"+file.getFileName());
                    ModLibrary.handle(root.toFile(),"toggle",toggle);
                    if(Files.exists(target))throw new AssertionError("Still enabled");
                    ModLibrary.handle(root.toFile(),"toggle",Map.of("game",game,"name",loader+"/"+file.getFileName()+".disabled"));
                    if(Files.mismatch(file,target)!=-1)throw new AssertionError("Different after toggle");
                    ModLibrary.handle(root.toFile(),"remove",toggle);
                    if(Files.exists(target))throw new AssertionError("remove");
                    out.println(row+"\tPASS");
                } catch (IOException rejected) {
                    if(Files.exists(target))throw new AssertionError("Left file after rejection");
                    out.println(row+"\t"+rejected.getMessage());
                }
            }
        }
        // Also evaluate ComponentPlan.jars, which pairs Architectury with the first
        // compatible Fabric API by default, including when the UI is in Quilt mode.
        try (PrintWriter out = new PrintWriter(Files.newBufferedWriter(root.resolve("pairs.tsv")))) {
            out.println("game\tloader\ttitle\tfile\tsha512\tdownload\tresult");
            for(String row:inputs) {
                String[] val=row.split("\t");
                String hash=api.get(val[0]+"-"+val[1]);
                if (!val[2].equals("Architectury API") || hash==null || !val[5].equals("verified")) continue;
                List<String> files = new ArrayList<>();
                for(String check:List.of(val[4],hash)) files.add(root.resolve("mod-cache/"+check+".jar").toString());
                try {
                    int count=(int)ModLibrary.handle(root.toFile(),"import",Map.of("game",val[0],"loader",val[1],"files",files));
                    if(count!=2) throw new AssertionError("Incomplete bundle");
                    for(String check:List.of(val[4],hash))
                        ModLibrary.handle(root.toFile(),"remove",Map.of("game",val[0],"name",val[1]+"/"+check+".jar"));
                    out.println(row+"\tPASS");
                } catch(IOException e) {out.println(row+"\t"+e.getMessage());}
            }
        }
    }
}
