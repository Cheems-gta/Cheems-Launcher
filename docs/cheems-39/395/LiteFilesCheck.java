package win.cheems.independent;

import java.io.IOException;
import java.nio.file.*;
import java.util.*;
import java.util.zip.*;

/** Storage test only. The synthetic LITEMOD contains no executable code. */
public final class LiteFilesCheck {
    public static void main(String[] args) throws Exception {
        Path root=Files.createTempDirectory("lite-files-");
        try {
            Path cache=Files.createDirectory(root.resolve("mod-cache"));
            Path source=cache.resolve("本地 Test.litemod");
            String name="liteloader/"+source.getFileName();
            for (String game : List.of("1.8","1.8.9","1.9","1.9.4","1.10","1.10.2",
                                       "1.11","1.11.2","1.12","1.12.1","1.12.2")) {
                try (var zip=new ZipOutputStream(Files.newOutputStream(source))) {
                    zip.putNextEntry(new ZipEntry("litemod.json"));
                    zip.write(("{\"name\":\"Test\",\"mcversion\":\""+game+"\"}").getBytes());
                    zip.closeEntry();
                }
                var file=Map.<String,Object>of("game",game,"loader","liteloader","files",List.of(source.toString()));
                var target=Map.<String,Object>of("game",game,"name",name);
                var disabled=Map.<String,Object>of("game",game,"name",name+".disabled");
                assert ModLibrary.handle(root.toFile(),"import",file).equals(1);
                Path actual=root.resolve("instances/"+game+"-liteloader/mods/"+source.getFileName());
                assert Files.mismatch(actual,source)==-1;
                assert ModLibrary.handle(root.toFile(),"list",target).equals(List.of(name));
                assert ModLibrary.handle(root.toFile(),"toggle",target).equals(name+".disabled");
                assert Files.notExists(actual);
                assert ModLibrary.handle(root.toFile(),"toggle",disabled).equals(name);
                assert ModLibrary.handle(root.toFile(),"remove",target).equals(true);
                assert Files.notExists(actual);
                Files.writeString(source,"invalid ZIP");
                try {
                    ModLibrary.handle(root.toFile(),"import",file);
                    throw new AssertionError("Corrupt archive accepted");
                } catch (IOException expected) { assert Files.notExists(actual); }
                System.out.println(game+" passed");
            }
        } finally {
            try (var files=Files.walk(root)) {
                for (Path path:files.sorted(Comparator.reverseOrder()).toList()) Files.delete(path);
            }
        }
    }
}
