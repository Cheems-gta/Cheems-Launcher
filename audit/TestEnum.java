package win.cheems.bootstrap;
import java.nio.file.*;
import java.util.jar.*;
public class TestEnum {
    private static Device attached;
    enum Device { EARTH(4); final int size; Device(int n){size=n;} }
    public static void main(String[] args) throws Throwable {
        try (JarFile jar=new JarFile(args[0])) {
            byte[] bytes=jar.getInputStream(jar.getJarEntry("net/minecraftforge/common/util/EnumHelper.class")).readAllBytes();
            Files.write(Path.of(args[1]),LegacyEnums.adapt(bytes));
            String callback = "net.minecraftforge.common.capabilities.CapabilityManager$2";
            byte[] original=jar.getInputStream(jar.getJarEntry(callback.replace('.','/')+".class")).readAllBytes();
            var adapter = new ForgeRegistryTweaker.Adapter();
            byte[] adapted = adapter.transform(callback, callback, original);
            assert !java.util.Arrays.equals(original, adapted);
            assert original == adapter.transform("unrelated", "unrelated", original);
            ForgeRegistryTweaker.setField(TestEnum.class.getDeclaredField("attached"),null,Device.EARTH);
            assert attached==Device.EARTH;
        }
        assert Device.valueOf("EARTH")==Device.EARTH;
        var value=(Device)LegacyEnums.makeEnum(Device.class,"NEW",1,new Class[]{int.class},new Object[]{8});
        LegacyEnums.publish(Device.class.getDeclaredField("$VALUES"),null,new Device[]{Device.EARTH,value});
        LegacyEnums.cleanEnumCache(Device.class);
        assert Device.valueOf("NEW")==value && value.size==8 && Device.values()[1]==value;
        try { LegacyEnums.publish(Device.class.getDeclaredField("size"),null,new byte[0]); throw new AssertionError("unexpected write"); } catch (IllegalArgumentException expected) {}
        System.out.println("enum constructor, values, cache and lookup passed");
    }
}
