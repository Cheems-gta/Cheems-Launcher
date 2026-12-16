package win.cheems.independent;

import java.io.*;
import java.nio.file.*;
import java.util.zip.*;

public final class DocumentArchiveCheck {
    static void create(Path path,String name,String extra) throws IOException {
        try (var zip=new ZipOutputStream(Files.newOutputStream(path))) {
            zip.putNextEntry(new ZipEntry(name));
            var out=new GZIPOutputStream(zip);
            out.write(new byte[]{10,0,0,0}); out.finish(); zip.closeEntry();
            zip.putNextEntry(new ZipEntry(extra)); zip.write(42); zip.closeEntry();
        }
    }
    public static void main(String[] args) throws Exception {
        Path root=Files.createTempDirectory("archive");
        Path zip=Files.createDirectory(root.resolve("mod-cache")).resolve("test.zip");
        create(zip,"中文/level.dat","中文/region/r.0.0.mca");
        File world=DocumentArchive.unpack(root.toFile(),zip.toString(),true);
        assert new File(world,"region/r.0.0.mca").isFile();
        for(String entry:new String[]{"../escape","other/level.dat","region/../../escape","/absolute"}) {
            create(zip,"level.dat",entry);
            try { DocumentArchive.unpack(root.toFile(),zip.toString(),true); throw new AssertionError(entry); }
            catch(IOException expected) {}
        }
        create(zip,"modrinth.index.json","overrides/config/中文.toml");
        assert new File(DocumentArchive.unpack(root.toFile(),zip.toString(),false),"overrides/config/中文.toml").isFile();
        create(zip,"modrinth.index.json","client-overrides/../escape");
        try { DocumentArchive.unpack(root.toFile(),zip.toString(),false); throw new AssertionError(); }
        catch(IOException expected) {}
        if(args.length!=0) {
            Files.copy(Path.of(args[0]),zip,StandardCopyOption.REPLACE_EXISTING);
            assert new File(DocumentArchive.unpack(root.toFile(),zip.toString(),true),"level.dat").length()>10;
        }
    }
}
