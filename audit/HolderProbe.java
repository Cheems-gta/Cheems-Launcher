import java.util.zip.ZipFile;
import java.nio.file.*;
import win.cheems.bootstrap.EarlyRegistryTweaker;

public class HolderProbe extends ClassLoader {
    private static final Object ITEM = new Object();
    public static void main(String[] args) throws Exception {
        HolderProbe probe=new HolderProbe();
        EarlyRegistryTweaker.Adapter adapter=new EarlyRegistryTweaker.Adapter();
        int checked=0;
        try (ZipFile jar=new ZipFile(args[0])) {
            for (String name : new String[]{args[1]+".common.registry.ObjectHolderRef",
                    args[1]+".common.registry.ItemStackHolderRef",
                    "net.minecraftforge.common.util.EnumHelper"}) {
                byte[] original=jar.getInputStream(jar.getEntry(name.replace('.','/')+".class")).readAllBytes();
                byte[] result=adapter.transform(name,name,original);
                if (original==result) throw new AssertionError(name);
                Class<?> cls=probe.defineClass(name,result,0,result.length);
                if (name.endsWith("HolderRef")) {
                    var prepare=cls.getDeclaredMethod("makeWritable",java.lang.reflect.Field.class);
                    prepare.setAccessible(true);
                    prepare.invoke(null,HolderProbe.class.getDeclaredField("ITEM"));
                }
                System.out.println("Checked "+cls.getName());
                checked++;
            }
        }
        if (checked!=3) throw new AssertionError();
    }
}
