import java.nio.ByteBuffer;
import org.lwjgl.BufferUtils;
import org.lwjgl.glfw.GLFW;
import org.lwjgl.opengl.GL;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL20;

public final class Probe {
    public static int check() throws Exception {
        try {
            return render();
        } catch (Throwable failure) {
            java.nio.file.Path report = java.nio.file.Path.of(System.getProperty("org.lwjgl.librarypath"), "failure.txt");
            try (java.io.PrintStream log = new java.io.PrintStream(java.nio.file.Files.newOutputStream(report))) {
                failure.printStackTrace(log);
            }
            return -21;
        }
    }

    private static int render() throws Exception {
        var temp = java.nio.file.Files.createTempFile("cheems-", ".tmp");
        java.nio.file.Files.delete(temp);
        if (!java.nio.file.Files.isSameFile(java.nio.file.Path.of("."),
                java.nio.file.Path.of(System.getProperty("user.home")))) return -35;
        Class<?> entry = Class.forName("net.minecraft.client.main.Main", false, Probe.class.getClassLoader());
        java.nio.file.Path client = java.nio.file.Path.of(
                entry.getProtectionDomain().getCodeSource().getLocation().toURI());
        if (!client.getFileName().toString().equals("client.jar")) return -20;
        if (!GLFW.glfwInit()) return -24;
        long window = 0;
        try {
            GLFW.glfwWindowHint(GLFW.GLFW_CONTEXT_VERSION_MAJOR, 3);
            GLFW.glfwWindowHint(GLFW.GLFW_CONTEXT_VERSION_MINOR, 2);
            GLFW.glfwWindowHint(GLFW.GLFW_OPENGL_PROFILE, GLFW.GLFW_OPENGL_CORE_PROFILE);
            window = GLFW.glfwCreateWindow(320, 240, "Cheems", 0, 0);
            if (window == 0) return -25;
            GLFW.glfwMakeContextCurrent(window);
            GL.createCapabilities();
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
                    || !near(pixel.get(1), 159) || !near(pixel.get(2), 223)) return -18;
            GLFW.glfwSwapBuffers(window);
            if (GLFW.glfwGetError(null) != GLFW.GLFW_NO_ERROR) return -26;
            int[] sprint = {0}, clicks = {0};
            var keyboard = org.lwjgl.glfw.GLFWKeyCallback.create((w, key, scan, action, mods) -> {
                if (key == GLFW.GLFW_KEY_LEFT_CONTROL) sprint[0] = 2 * sprint[0] + action;
            });
            var mouse = org.lwjgl.glfw.GLFWMouseButtonCallback.create((w, button, action, mods) -> {
                if (button == GLFW.GLFW_MOUSE_BUTTON_LEFT) clicks[0] = 2 * clicks[0] + action;
            });
            try {
                GLFW.glfwSetKeyCallback(window, keyboard);
                GLFW.glfwSetMouseButtonCallback(window, mouse);
                GLFW.glfwPollEvents();
                if (sprint[0] != 2 || clicks[0] != 2) return -27;
            } finally {
                GLFW.glfwSetKeyCallback(window, null);
                GLFW.glfwSetMouseButtonCallback(window, null);
                keyboard.free();
                mouse.free();
            }
            System.out.println("Cheems renderer: " + version);
            System.out.println("Cheems resolved the official 1.21.1 client entry point");
            return Runtime.version().feature();
        } finally {
            GL.setCapabilities(null);
            if (window != 0) GLFW.glfwDestroyWindow(window);
            GLFW.glfwTerminate();
        }
    }

    private static boolean near(byte value, int expected) {
        return Math.abs(Byte.toUnsignedInt(value) - expected) <= 3;
    }
}
