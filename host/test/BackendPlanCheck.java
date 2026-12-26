package win.cheems.independent;
import java.io.*;
import java.nio.file.Files;
import java.util.zip.*;

public class BackendPlanCheck {
    public static void main(String[] args) throws Exception {
        File root = Files.createTempDirectory("backend").toFile();
        File mods = new File(root,"mods");
        assert mods.mkdir();
        File iris = new File(mods,"renamed.jar");
        try (ZipOutputStream zip = new ZipOutputStream(new FileOutputStream(iris))) {
            zip.putNextEntry(new ZipEntry("fabric.mod.json"));
            zip.write("{\"id\":\"iris\"}".getBytes());
        }
        for (int n=0;n<8;n++) {
            BackendPlan p = new BackendPlan(root,"1.21.1","fabric",21,(n&1)>0,(n&2)>0,(n&4)>0);
            assert p.mesa() == (n==4);
            assert p.fixedFunction() == ((n&1)>0);
        }
        assert !new BackendPlan(root,"1.21.1","",21,false,false,true).mesa();
        assert iris.renameTo(new File(mods,"iris-1.jar.disabled"));
        assert !new BackendPlan(root,"1.21.1","fabric",21,false,false,true).mesa();
        assert new BackendPlan(root,"26.3","",25,false,false,true).mesa();
        assert new BackendPlan(root,"1.21.11","",21,false,false,true).mesa();
    }
}
