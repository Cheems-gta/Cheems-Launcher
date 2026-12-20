package win.cheems.independent;

import java.io.IOException;
import java.nio.file.*;
import java.util.*;

/** Pair distinct official files from a single picker row, using the host import and toggle paths. */
public final class VerifyCollisions {
    public static void main(String[] args) throws Exception {
        Path root = Path.of(args[0]).toRealPath();
        Map<String,List<String[]>> groups = new LinkedHashMap<>();
        Map<String,String> api = new HashMap<>();
        for (String line : Files.readAllLines(root.resolve("files.tsv"))) {
            String[] f = line.split("\t");
            if (!f[5].equals("verified")) continue;
            groups.computeIfAbsent(f[0]+"/"+f[1]+"/"+f[2],k -> new ArrayList<>()).add(f);
            if (f[2].equals("Fabric API")) api.putIfAbsent(f[0]+"/"+f[1],f[4]);
        }
        List<String> results = new ArrayList<>();
        for (List<String[]> group : groups.values()) for (int i=1; i<group.size(); i++) {
            String[] a=group.get(0), b=group.get(i);
            if (a[4].equals(b[4])) continue;
            String game=a[0], loader=a[1];
            Path cache=root.resolve("mod-cache");
            Path first=cache.resolve(a[4]+".jar"), next=cache.resolve(b[4]+".jar");
            List<String> paths = new ArrayList<>();
            String dependency=api.get(game+"/"+loader);
            if (a[2].equals("Architectury API") && dependency!=null)
                paths.add(cache.resolve(dependency+".jar").toString());
            paths.add(first.toString());
            Path folder=ModLibrary.prepareInstanceMods(root.toFile(),game,loader).toPath();
            try (var files=Files.list(folder)) {assert files.findAny().isEmpty();}
            int added=(int)ModLibrary.handle(root.toFile(),"import",Map.of("game",game,"loader",loader,"files",paths));
            assert added==paths.size();
            String status="allowed";
            try {
                ModLibrary.handle(root.toFile(),"import",Map.of("game",game,"loader",loader,"files",List.of(next.toString())));
                paths.add(next.toString());
            } catch(IOException err) {
                if (!err.getMessage().contains("重复")) throw err;
                assert Files.notExists(folder.resolve(next.getFileName()));
                status="blocked";
            }
            assert Files.mismatch(first,folder.resolve(first.getFileName()))==-1;
            for(String file:paths)
                ModLibrary.handle(root.toFile(),"remove",Map.of("game",game,"name",loader+"/"+Path.of(file).getFileName()));
            results.add(String.join("\t",game,loader,a[2],a[3],b[3],status));
        }
        Files.write(root.resolve("collisions.tsv"),results);
    }
}
