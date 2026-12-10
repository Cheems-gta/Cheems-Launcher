import java.nio.ByteBuffer;
import org.lwjgl.BufferUtils;
import org.lwjgl.opengl.GL;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL20;

public final class Probe {
    private static native boolean swapFrame(long window);

    public static int check(long window) throws Exception {
        try {
            return render(window);
        } catch (Throwable failure) {
            java.nio.file.Path report = java.nio.file.Path.of(System.getProperty("org.lwjgl.librarypath"), "failure.txt");
            try (java.io.PrintStream log = new java.io.PrintStream(java.nio.file.Files.newOutputStream(report))) {
                failure.printStackTrace(log);
            }
            return -21;
        }
    }

    private static int render(long window) throws Exception {
        Class<?> entry = Class.forName("net.minecraft.client.main.Main", false, Probe.class.getClassLoader());
        java.nio.file.Path client = java.nio.file.Path.of(
                entry.getProtectionDomain().getCodeSource().getLocation().toURI());
        if (!client.getFileName().toString().equals("client.jar")) return -20;
        GL.createCapabilities();
        try {
            String version = GL11.glGetString(GL11.GL_VERSION);
            if (version == null || !version.contains("MobileGlues")) return -19;
            int shader = GL20.glCreateShader(GL20.GL_VERTEX_SHADER);
            try {
                GL20.glShaderSource(shader, "#version 150\nin vec4 Position;\nvoid main() { gl_Position = Position; }");
                GL20.glCompileShader(shader);
                if (GL20.glGetShaderi(shader, GL20.GL_COMPILE_STATUS) == GL11.GL_FALSE) {
                    throw new IllegalStateException(GL20.glGetShaderInfoLog(shader));
                }
            } finally {
                GL20.glDeleteShader(shader);
            }
            GL11.glClearColor(.125f, .625f, .875f, 1f);
            GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
            ByteBuffer pixel = BufferUtils.createByteBuffer(4);
            GL11.glReadPixels(0, 0, 1, 1, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, pixel);
            if (GL11.glGetError() != GL11.GL_NO_ERROR || !near(pixel.get(0), 32)
                    || !near(pixel.get(1), 159) || !near(pixel.get(2), 223) || !swapFrame(window)) return -18;
            System.out.println("Cheems renderer: " + version);
            System.out.println("Cheems resolved the official 1.21.1 client entry point");
            return Runtime.version().feature();
        } finally {
            GL.setCapabilities(null);
        }
    }

    private static boolean near(byte value, int expected) {
        return Math.abs(Byte.toUnsignedInt(value) - expected) <= 3;
    }
}
