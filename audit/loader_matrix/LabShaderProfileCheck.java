package win.cheems.independent;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

public class LabShaderProfileCheck {
    public static void main(String[] args) throws Exception {
        Path tmp = Path.of(args[0]);
        for (String version : new String[]{"1.17","1.17.1", "1.18.1", "1.18", "1.21.1", "1.20.1"}) {
            Path dir = Files.createDirectory(tmp.resolve(version + "-fabric"));
            Path settings = Files.createDirectory(dir.resolve("config")).resolve("iris.properties");
            Path packs = Files.createDirectory(dir.resolve("shaderpacks"));
            Path pack = packs.resolve("test.zip");
            assert LabShaderProfile.inspect(dir.toString())==0;
            for (String pass : new String[]{"final","gbuffers_entities","world0/gbuffers_terrain"}) {
                try (ZipOutputStream out = new ZipOutputStream(Files.newOutputStream(pack))) {
                    for (String ext : new String[]{".fsh",".vsh"}) {
                        out.putNextEntry(new ZipEntry("shaders/"+pass+ext));
                        out.write(1);
                        out.closeEntry();
                    }
                }
                String value = "shaderPack=test.zip\nenableShaders=true\n";
                Files.writeString(settings,value);
                boolean expected = !pass.equals("final") && (version.equals("1.17.1") || version.equals("1.18.1"));
                assert LabShaderProfile.needsGeometry(dir.toString()) == expected;
                if (pass.equals("final")) {
                    int mask=version.equals("1.17") ? 3 : version.equals("1.18") ? 1 : 0;
                    assert LabShaderProfile.inspect(dir.toString())==mask;
                }
                assert Files.readString(settings).equals(value);
                for (String bad : new String[]{value.replace("true","false"), value.replace("test.zip","../shaderpacks/test.zip")}) {
                    Files.writeString(settings,bad);
                    assert LabShaderProfile.inspect(dir.toString())==0;
                }
            }
            for (String world : new String[]{"shaders/","shaders/world0/"}) {
                try (ZipOutputStream out = new ZipOutputStream(Files.newOutputStream(pack))) {
                    for (String program : new String[]{"gbuffers_terrain","deferred"}) {
                        for (String ext : new String[]{".vsh",".fsh"}) {
                            out.putNextEntry(new ZipEntry(world+program+ext));
                            out.write(1);
                            out.closeEntry();
                        }
                    }
                }
                Files.writeString(settings,"shaderPack=test.zip\n");
                assert LabShaderProfile.needsGeometry(dir.toString()) == version.equals("1.18.1");
            }
            Files.writeString(settings,"shaderPack=link.zip\n");
            Files.createSymbolicLink(packs.resolve("link.zip"),pack);
            assert LabShaderProfile.inspect(dir.toString())==0;
            System.out.println(version+" pack scope, disabled, traversal, symlink and preservation OK");
        }
    }
}
