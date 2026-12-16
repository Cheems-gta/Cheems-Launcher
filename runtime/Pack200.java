package java.util.jar;

import java.io.IOException;
import java.io.InputStream;

/** The two Java 8 API signatures used by Forge's 1.12 binary patch reader.
 * No pack implementation is embedded. Only the pinned Glavo backport is used.
 */
public final class Pack200 {
    private Pack200() {}
    public interface Unpacker {
        void unpack(InputStream input, JarOutputStream out) throws IOException;
    }
    public static Unpacker newUnpacker() {
        return (input,out) -> {
            try {
                ClassLoader loader=ClassLoader.getSystemClassLoader();
                Class<?> factory=loader.loadClass("org.glavo.pack200.Pack200");
                Object reader=factory.getMethod("newUnpacker").invoke(null);
                Class<?> api=loader.loadClass("org.glavo.pack200.Pack200$Unpacker");
                api.getMethod("unpack",InputStream.class,JarOutputStream.class).invoke(reader,input,out);
            } catch (ReflectiveOperationException unavailable) {
                throw new IOException("Cannot decode Forge patch archive", unavailable);
            }
        };
    }
}
