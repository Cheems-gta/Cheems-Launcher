package win.cheems.independent;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

public class LabShaderProfileCheck {
    public static void main(String[] args) throws Exception {
        Path tmp = Path.of(args[0]);
        for (String version : new String[]{"1.17.1", "1.18.1", "1.18", "1.21.1", "1.20.1"}) {
            Path dir = Files.createDirectory(tmp.resolve(version + "-fabric"));
            Path settings = Files.createDirectory(dir.resolve("config")).resolve("iris.properties");
            Path packs = Files.createDirectory(dir.resolve("shaderpacks"));
            Path pack = packs.resolve("test.zip");
            assert !LabShaderProfile.needsGeometry(dir.toString());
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
                assert Files.readString(settings).equals(value);
                for (String bad : new String[]{value.replace("true","false"), value.replace("test.zip","../shaderpacks/test.zip")}) {
                    Files.writeString(settings,bad);
                    assert !LabShaderProfile.needsGeometry(dir.toString());
                }
            }
            Files.writeString(settings,"shaderPack=link.zip\n");
            Files.createSymbolicLink(packs.resolve("link.zip"),pack);
            assert !LabShaderProfile.needsGeometry(dir.toString());
            System.out.println(version+" pack scope, disabled, traversal, symlink and preservation OK");
        }
    }
}
