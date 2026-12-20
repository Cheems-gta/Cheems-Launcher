package win.cheems.independent;

import java.io.*;
import java.nio.file.*;
import java.util.*;
import java.util.zip.*;
import java.nio.charset.StandardCharsets;

public final class ModCollisionCheck {
    private static Path root;
    private static String game,loader;
    private static Path jar(String name,String meta,String value) throws Exception {
        Path file = root.resolve("mod-cache/"+name);
        try (ZipOutputStream z = new ZipOutputStream(Files.newOutputStream(file))) {
            z.putNextEntry(new ZipEntry(meta));
            z.write(value.getBytes(StandardCharsets.UTF_8));
            z.putNextEntry(new ZipEntry("example.txt"));
            z.write(name.getBytes(StandardCharsets.UTF_8));
        }
        return file;
    }
    private static int install(Path... files) throws Exception {
        return (int)ModLibrary.handle(root.toFile(),"import",Map.of("game",game,"loader",loader,
                "files",Arrays.stream(files).map(Path::toString).toList()));
    }
    private static void toggle(String name) throws Exception {
        ModLibrary.handle(root.toFile(),"toggle",Map.of("game",game,"name",loader+"/"+name));
    }
    interface Operation { void run() throws Exception; }
    private static void reject(Operation action) throws Exception {
        try { action.run(); throw new AssertionError("expected collision "+loader); }
        catch (IOException e) {
            assert e.getMessage().contains("demo") && e.getMessage().contains("first.")
                    && e.getMessage().contains("next.") : e;
        }
    }
    private static void check(String version,String type,String meta,String declaration) throws Exception {
        game=version;
        loader=type;
        root=Files.createTempDirectory("id-collision");
        Files.createDirectory(root.resolve("mod-cache"));
        String ext=type.equals("liteloader")?".litemod":".jar";
        Path a=jar("first"+ext,meta,declaration);
        Path b=jar("next"+ext,meta,declaration);
        Path c=jar("other"+ext,meta,declaration.replace("demo","other"));
        Path active=ModLibrary.prepareInstanceMods(root.toFile(),game,loader).toPath();
        reject(()->install(a,b));
        assert !Files.exists(active.resolve(a.getFileName())) && !Files.exists(active.resolve(b.getFileName()));
        assert install(a)==1;
        reject(()->install(c,b));
        assert Files.exists(active.resolve(a.getFileName())) && !Files.exists(active.resolve(c.getFileName()));
        toggle("first"+ext);
        assert install(b,c)==2;
        reject(()->toggle("first"+ext+".disabled"));
        assert Files.exists(active.resolve("first"+ext+".disabled"));
        toggle("next"+ext);
        toggle("first"+ext+".disabled");
        System.out.println(game+" "+loader+" "+meta+" passed");
    }
    public static void main(String[] args) throws Exception {
        String toml="[[mods]]\n modId = 'demo' # declared\n"
                +"description='''\n[[mods]]\nmodId='example'\n'''\n[[dependencies.demo]]\nmodId=\"minecraft\"\n";
        check("1.21.1","forge","META-INF/mods.toml",toml);
        check("1.21.1","neoforge","META-INF/neoforge.mods.toml",toml);
        check("1.20.1","neoforge","META-INF/mods.toml",toml);
        check("1.12.2","forge","mcmod.info","[{\"modid\":\"demo\"}]");
        check("1.12.2","forge","mcmod.info","{\"modList\":[{\"modid\":\"demo\"}]}");
        check("1.21.1","quilt","quilt.mod.json","{\"quilt_loader\":{\"id\":\"demo\"}}");
        check("1.12.2","liteloader","litemod.json","{\"name\":\"demo\"}");
        for (String type : List.of("quilt","legacyfabric","fabric"))
            check(type.equals("legacyfabric")?"1.12.2":"1.21.1",type,"fabric.mod.json","{\"id\":\"demo\"}");
    }
}
