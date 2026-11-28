import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;
import org.lwjgl.glfw.GLFW;
import org.lwjgl.opengl.GL;
import org.lwjgl.opengl.GL11;
import org.lwjgl.BufferUtils;

// Original diagnostic, no Minecraft files or account session.
public final class GraphicsProbe {
    public static void main(String[] args) throws Exception {
        if (args.length != 1) throw new IllegalArgumentException("Expected private result path");
        if (!GLFW.glfwInit()) throw new IllegalStateException("GLFW init failed");
        long window = 0;
        try {
            GLFW.glfwWindowHint(GLFW.GLFW_CONTEXT_VERSION_MAJOR, 3);
            GLFW.glfwWindowHint(GLFW.GLFW_CONTEXT_VERSION_MINOR, 2);
            GLFW.glfwWindowHint(GLFW.GLFW_OPENGL_PROFILE, GLFW.GLFW_OPENGL_CORE_PROFILE);
            window = GLFW.glfwCreateWindow(320, 240, "Cheems graphics diagnostic", 0, 0);
            if (window == 0) throw new IllegalStateException("Window creation failed");
            GLFW.glfwMakeContextCurrent(window);
            GL.createCapabilities();
            String version = GL11.glGetString(GL11.GL_VERSION);
            String renderer = GL11.glGetString(GL11.GL_RENDERER);
            if (version == null || renderer == null) throw new IllegalStateException("No GL context");
            // Test two distinct real clears and read back the center pixel before swapping.
            checkColor(1, 0, 0);
            GLFW.glfwSwapBuffers(window);
            GLFW.glfwPollEvents();
            checkColor(0, 1, 0);
            GLFW.glfwSwapBuffers(window);
            GLFW.glfwPollEvents();
            String result = "CHEEMS_GL_OK\nJava " + System.getProperty("java.version") + "\n"
                + System.getProperty("os.arch") + "\nGL " + version.replace('\n', ' ')
                + "\nRenderer " + renderer.replace('\n', ' ') + "\nPixel red and green verified";
            Files.write(Paths.get(args[0]), result.getBytes(StandardCharsets.UTF_8));
            System.out.println(result);
        } finally {
            GL.setCapabilities(null);
            if (window != 0) GLFW.glfwDestroyWindow(window);
            GLFW.glfwTerminate();
        }
    }

    private static void checkColor(int r, int g, int b) {
        GL11.glViewport(0, 0, 320, 240);
        GL11.glClearColor(r, g, b, 1);
        GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
        GL11.glFinish();
        ByteBuffer pixel = BufferUtils.createByteBuffer(4);
        GL11.glReadPixels(32, 32, 1, 1, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, pixel);
        if (Math.abs((pixel.get(0) & 255) - r * 255) > 12
                || Math.abs((pixel.get(1) & 255) - g * 255) > 12
                || Math.abs((pixel.get(2) & 255) - b * 255) > 12
                || GL11.glGetError() != GL11.GL_NO_ERROR)
            throw new IllegalStateException("OpenGL pixel readback mismatch");
    }
}
