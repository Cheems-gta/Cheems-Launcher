package win.cheems.diagnostics;

import java.nio.ByteBuffer;
import java.nio.FloatBuffer;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;
import org.lwjgl.glfw.GLFW;
import org.lwjgl.opengl.GL;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL12;
import org.lwjgl.opengl.GL13;
import org.lwjgl.opengl.GL15;
import org.lwjgl.opengl.GL20;
import org.lwjgl.opengl.GL30;
import org.lwjgl.BufferUtils;

// Original diagnostic, no Minecraft files or account session.
public final class GraphicsProbe {
    public static void main(String[] args) throws Throwable {
        try {
            run(args);
        } catch (Throwable failure) {
            System.err.println("CHEEMS_GL_FAILED: " + failure);
            failure.printStackTrace();
            throw failure;
        }
    }

    private static void run(String[] args) throws Exception {
        if (args.length < 1 || args.length > 2) throw new IllegalArgumentException("Expected private result path");
        for (String module : new String[] {
                "org.lwjgl.util.freetype.FreeType", "org.lwjgl.openal.AL10",
                "org.lwjgl.stb.STBImage", "org.lwjgl.util.tinyfd.TinyFileDialogs"}) {
            Class.forName(module, false, GraphicsProbe.class.getClassLoader());
        }
        if (args.length == 2) verifyClientEntry(Paths.get(args[1]));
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
            System.out.println("Graphics stage: basic clears and swaps verified");
            checkTexturedPipeline(window);
            verifyTouchCallbacks(window, Paths.get(args[0]));
            verifyMultiTouchCallbacks(window, Paths.get(args[0]));
            String result = "CHEEMS_GL_OK\nJava " + System.getProperty("java.version") + "\n"
                + System.getProperty("os.arch") + "\nGL " + version.replace('\n', ' ')
                + "\nRenderer " + renderer.replace('\n', ' ') + "\nPixel red and green verified"
                + "\nShader texture VBO VAO FBO depth verified\nMobile LWJGL modules resolved\nAndroid touch key mouse cursor verified\nDirect touch hidden cursor mode verified\nSynthetic Android multi-touch movement look jump cancel verified\nVirtual joystick diagonal cardinal neutral verified\nCustom layout key callback verified\nFCL chord overlap and release verified\nHotbar scroll callbacks verified";
            // Publish the complete result atomically, after all graphics assertions.
            if (args.length == 2) result += "\nOfficial 1.21.1 client main resolved";
            Path target = Paths.get(args[0]);
            Path temporary = target.resolveSibling(target.getFileName() + ".tmp");
            Files.write(temporary, result.getBytes(StandardCharsets.UTF_8));
            Files.move(temporary, target, StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
            System.out.println(result);
        } finally {
            GL.setCapabilities(null);
            if (window != 0) GLFW.glfwDestroyWindow(window);
            GLFW.glfwTerminate();
        }
    }


    private static void verifyTouchCallbacks(long window, Path marker) throws Exception {
        // Real MotionEvents are injected by adb into the Android overlay only.
        // No diagnostic directly calls a GLFW input callback.
        boolean[] events = new boolean[5];
        org.lwjgl.glfw.GLFWKeyCallback key = org.lwjgl.glfw.GLFWKeyCallback.create((w,k,s,a,m) -> {
            if (k == GLFW.GLFW_KEY_W && a == GLFW.GLFW_PRESS) events[0] = true;
            if (k == GLFW.GLFW_KEY_W && a == GLFW.GLFW_RELEASE && events[0]) events[1] = true;
        });
        org.lwjgl.glfw.GLFWMouseButtonCallback mouse = org.lwjgl.glfw.GLFWMouseButtonCallback.create((w,b,a,m) -> {
            if (b == GLFW.GLFW_MOUSE_BUTTON_LEFT && a == GLFW.GLFW_PRESS && events[4]) events[2] = true;
            if (b == GLFW.GLFW_MOUSE_BUTTON_LEFT && a == GLFW.GLFW_RELEASE && events[2]) events[3] = true;
        });
        org.lwjgl.glfw.GLFWCursorPosCallback cursor = org.lwjgl.glfw.GLFWCursorPosCallback.create((w,x,y) -> {
            if (Double.isFinite(x) && Double.isFinite(y) && (x != 0 || y != 0)) events[4] = true;
        });
        GLFW.glfwShowWindow(window);
        GLFW.glfwSetInputMode(window, GLFW.GLFW_CURSOR, GLFW.GLFW_CURSOR_HIDDEN);
        GLFW.glfwSetKeyCallback(window,key);
        GLFW.glfwSetMouseButtonCallback(window,mouse);
        GLFW.glfwSetCursorPosCallback(window,cursor);
        GLFW.glfwPollEvents();
        Files.writeString(marker.resolveSibling("cheems-touch-ready.txt"),"READY");
        boolean keyAcknowledged = false;
        long deadline = System.nanoTime() + 120_000_000_000L;
        try {
            while (System.nanoTime() < deadline) {
                GLFW.glfwPollEvents();
                if (!keyAcknowledged && events[0] && events[1]) {
                    keyAcknowledged = true;
                    Files.writeString(marker.resolveSibling("cheems-touch-key.txt"),"KEY_OK");
                    System.out.println("Graphics stage: W press and release received");
                }
                if (events[0] && events[1] && events[2] && events[3] && events[4]) {
                    if (GLFW.glfwGetInputMode(window, GLFW.GLFW_CURSOR) != GLFW.GLFW_CURSOR_HIDDEN)
                        throw new IllegalStateException("Direct touch cursor mode changed");
                    return;
                }
                Thread.sleep(16);
            }
            throw new IllegalStateException("Touch callback timeout: " + java.util.Arrays.toString(events));
        } finally {
            GLFW.glfwSetKeyCallback(window,null);
            GLFW.glfwSetMouseButtonCallback(window,null);
            GLFW.glfwSetCursorPosCallback(window,null);
            key.free();mouse.free();cursor.free();
        }
    }

    private static void verifyMultiTouchCallbacks(long window, Path marker) throws Exception {
        // The Android UI dispatches a fixed sequence of multi-pointer MotionEvents.
        // Assertions are made only from the embedded JVM's actual GLFW callbacks.
        java.util.List<Double> scrollEvents = new java.util.ArrayList<>();
        org.lwjgl.glfw.GLFWScrollCallback scroll = org.lwjgl.glfw.GLFWScrollCallback.create((w,x,y) -> {
            scrollEvents.add(x == 0 ? y : Double.NaN);
        });
        int[] counts = new int[14]; // W, space, D, A, S, Q, Ctrl down/up
        boolean[] held = new boolean[7];
        boolean[] checks = new boolean[6]; // jump+W, look+W+jump, space release, W+D, neutral before finger lift
        boolean[] invalid = {false};
        double[] last = {Double.NaN, Double.NaN};
        int[] lookMoves = {0};
        org.lwjgl.glfw.GLFWKeyCallback key = org.lwjgl.glfw.GLFWKeyCallback.create((w,k,s,a,m) -> {
            if (a != GLFW.GLFW_PRESS && a != GLFW.GLFW_RELEASE) return;
            boolean down = a == GLFW.GLFW_PRESS;
            int index = k==GLFW.GLFW_KEY_W?0:k==GLFW.GLFW_KEY_SPACE?1:
                k==GLFW.GLFW_KEY_D?2:k==GLFW.GLFW_KEY_A?3:k==GLFW.GLFW_KEY_S?4:k==GLFW.GLFW_KEY_Q?5:k==GLFW.GLFW_KEY_LEFT_CONTROL?6:-1;
            if(index<0)return;
            if(held[index]==down)invalid[0]=true;
            counts[index*2+(down?0:1)]++;
            held[index]=down;
            if(held[0]&&held[4]||held[2]&&held[3])invalid[0]=true;
            if(index==5&&down&&held[6])checks[5]=true;
            if(index==1&&down&&held[0])checks[0]=true;
            if(index==1&&!down&&held[0])checks[2]=true;
            if(held[0]&&held[2])checks[3]=true;
            if(index==4&&!down&&!held[0]&&!held[2]&&!held[3])checks[4]=true;
        });
        org.lwjgl.glfw.GLFWCursorPosCallback cursor = org.lwjgl.glfw.GLFWCursorPosCallback.create((w,x,y) -> {
            if (!Double.isFinite(x) || !Double.isFinite(y)) return;
            if (held[0]) {
                if (Double.isFinite(last[0]) && Math.abs(x-last[0])+Math.abs(y-last[1])>1) {
                    lookMoves[0]++;
                    if (held[1]) checks[1]=true;
                }
                last[0]=x; last[1]=y;
            }
        });
        GLFW.glfwSetKeyCallback(window,key);
        GLFW.glfwSetCursorPosCallback(window,cursor);
        GLFW.glfwSetScrollCallback(window,scroll);
        try {
            GLFW.glfwSetInputMode(window,GLFW.GLFW_CURSOR,GLFW.GLFW_CURSOR_DISABLED);
            GLFW.glfwPollEvents();
            Files.writeString(marker.resolveSibling("cheems-multitouch-request.txt"),"REQUEST");
            long deadline=System.nanoTime()+60_000_000_000L;
            while (System.nanoTime()<deadline) {
                GLFW.glfwPollEvents();
                if (Files.isRegularFile(marker.resolveSibling("cheems-multitouch-dispatched.txt")) &&
                    java.util.Arrays.equals(counts,new int[]{2,2,1,1,1,1,1,1,1,1,1,1,1,1}) &&
                    !held[0] && !held[1] && !held[2] && !held[3] && !held[4] && !held[5] && !held[6] &&
                    scrollEvents.equals(java.util.Arrays.asList(1.0,-1.0)) &&
                    !invalid[0] && checks[0] && checks[1] && checks[2] && checks[3] && checks[4] && checks[5] && lookMoves[0]>=1) {
                    System.out.println("Graphics stage: multi-pointer GLFW movement, jump, look and cancel verified");
                    return;
                }
                Thread.sleep(16);
            }
            throw new IllegalStateException("Multi-touch callback timeout: counts="+
                java.util.Arrays.toString(counts)+" overlap="+java.util.Arrays.toString(checks)+
                " scroll="+scrollEvents+" lookMoves="+lookMoves[0]+" held="+java.util.Arrays.toString(held));
        } finally {
            GLFW.glfwSetInputMode(window,GLFW.GLFW_CURSOR,GLFW.GLFW_CURSOR_HIDDEN);
            GLFW.glfwSetKeyCallback(window,null);
            GLFW.glfwSetCursorPosCallback(window,null);
            GLFW.glfwSetScrollCallback(window,null);
            scroll.free();key.free();cursor.free();
        }
    }

    private static void verifyClientEntry(Path expectedJar) throws Exception {
        Class<?> entry = Class.forName("net.minecraft.client.main.Main", false, GraphicsProbe.class.getClassLoader());
        Path source = Paths.get(entry.getProtectionDomain().getCodeSource().getLocation().toURI());
        if (!Files.isSameFile(source, expectedJar)) throw new IllegalStateException("Unexpected client code source");
        java.lang.reflect.Method main = entry.getMethod("main", String[].class);
        if (!java.lang.reflect.Modifier.isStatic(main.getModifiers()) || main.getReturnType() != void.class)
            throw new IllegalStateException("Unexpected client entry signature");
    }

    private static int compileShader(int type, String source) {
        int shader = GL20.glCreateShader(type);
        GL20.glShaderSource(shader, source);
        GL20.glCompileShader(shader);
        if (GL20.glGetShaderi(shader, GL20.GL_COMPILE_STATUS) == GL11.GL_FALSE)
            throw new IllegalStateException("GLSL compilation failed: " + GL20.glGetShaderInfoLog(shader));
        return shader;
    }

    private static void verifyPixel(int x, int y, int r, int g, int b) {
        ByteBuffer pixel = BufferUtils.createByteBuffer(4);
        GL11.glReadPixels(x, y, 1, 1, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, pixel);
        int pr = pixel.get(0) & 255, pg = pixel.get(1) & 255, pb = pixel.get(2) & 255;
        if (Math.abs(pr - r) > 12 || Math.abs(pg - g) > 12 || Math.abs(pb - b) > 12)
            throw new IllegalStateException("FBO pixel mismatch at " + x + "," + y
                + ": " + pr + "," + pg + "," + pb + " expected " + r + "," + g + "," + b);
    }

    // Test a small original textured scene, not a copy of Minecraft.
    // Four texture quadrants, a depth-occluded draw, and FBO->window blit.
    private static void checkTexturedPipeline(long window) {
        System.out.println("Graphics stage: compile GLSL 150");
        int vs = compileShader(GL20.GL_VERTEX_SHADER,
            "#version 150\nin vec2 position;\nin vec2 uv;\nout vec2 texUV;\nuniform float depthZ;\n"
            + "void main(){texUV=uv;gl_Position=vec4(position,depthZ,1.0);}\n");
        int fs = compileShader(GL20.GL_FRAGMENT_SHADER,
            "#version 150\nin vec2 texUV;\nout vec4 fragColor;\nuniform sampler2D tex;\nuniform float tint;\n"
            + "void main(){fragColor=vec4(texture(tex,texUV).rgb*tint,1.0);}\n");
        int program = GL20.glCreateProgram();
        GL20.glAttachShader(program, vs);
        GL20.glAttachShader(program, fs);
        GL20.glBindAttribLocation(program, 0, "position");
        GL20.glBindAttribLocation(program, 1, "uv");
        GL30.glBindFragDataLocation(program, 0, "fragColor");
        GL20.glLinkProgram(program);
        if (GL20.glGetProgrami(program, GL20.GL_LINK_STATUS) == GL11.GL_FALSE)
            throw new IllegalStateException("GLSL link failed: " + GL20.glGetProgramInfoLog(program));
        GL20.glDeleteShader(vs);
        GL20.glDeleteShader(fs);
        System.out.println("Graphics stage: shaders linked");

        int vao = GL30.glGenVertexArrays();
        GL30.glBindVertexArray(vao);
        int vbo = GL15.glGenBuffers();
        GL15.glBindBuffer(GL15.GL_ARRAY_BUFFER, vbo);
        FloatBuffer vertices = BufferUtils.createFloatBuffer(24);
        vertices.put(new float[] {
            -1,-1,0,0, 1,-1,1,0, 1,1,1,1,
            -1,-1,0,0, 1,1,1,1, -1,1,0,1
        }).flip();
        GL15.glBufferData(GL15.GL_ARRAY_BUFFER, vertices, GL15.GL_STATIC_DRAW);
        GL20.glVertexAttribPointer(0, 2, GL11.GL_FLOAT, false, 16, 0L);
        GL20.glVertexAttribPointer(1, 2, GL11.GL_FLOAT, false, 16, 8L);
        GL20.glEnableVertexAttribArray(0);
        GL20.glEnableVertexAttribArray(1);

        int source = GL11.glGenTextures();
        GL13.glActiveTexture(GL13.GL_TEXTURE0);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, source);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MIN_FILTER, GL11.GL_NEAREST);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MAG_FILTER, GL11.GL_NEAREST);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_WRAP_S, GL12.GL_CLAMP_TO_EDGE);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_WRAP_T, GL12.GL_CLAMP_TO_EDGE);
        ByteBuffer texels = BufferUtils.createByteBuffer(16);
        texels.put(new byte[] {
            (byte)255,0,0,(byte)255, 0,(byte)255,0,(byte)255,
            0,0,(byte)255,(byte)255, (byte)255,(byte)255,0,(byte)255
        }).flip();
        GL11.glTexImage2D(GL11.GL_TEXTURE_2D, 0, GL11.GL_RGBA8, 2, 2, 0,
            GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, texels);

        int target = GL11.glGenTextures();
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, target);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MIN_FILTER, GL11.GL_NEAREST);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MAG_FILTER, GL11.GL_NEAREST);
        GL11.glTexImage2D(GL11.GL_TEXTURE_2D, 0, GL11.GL_RGBA8, 64, 64, 0,
            GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, (ByteBuffer)null);
        int fbo = GL30.glGenFramebuffers();
        GL30.glBindFramebuffer(GL30.GL_FRAMEBUFFER, fbo);
        GL30.glFramebufferTexture2D(GL30.GL_FRAMEBUFFER, GL30.GL_COLOR_ATTACHMENT0,
            GL11.GL_TEXTURE_2D, target, 0);
        int depth = GL30.glGenRenderbuffers();
        GL30.glBindRenderbuffer(GL30.GL_RENDERBUFFER, depth);
        GL30.glRenderbufferStorage(GL30.GL_RENDERBUFFER, GL30.GL_DEPTH_COMPONENT24, 64, 64);
        GL30.glFramebufferRenderbuffer(GL30.GL_FRAMEBUFFER, GL30.GL_DEPTH_ATTACHMENT,
            GL30.GL_RENDERBUFFER, depth);
        int status = GL30.glCheckFramebufferStatus(GL30.GL_FRAMEBUFFER);
        if (status != GL30.GL_FRAMEBUFFER_COMPLETE)
            throw new IllegalStateException("Framebuffer incomplete: 0x" + Integer.toHexString(status));
        System.out.println("Graphics stage: texture and framebuffer ready");

        GL11.glViewport(0, 0, 64, 64);
        GL11.glDisable(GL11.GL_BLEND);
        GL11.glDisable(GL11.GL_CULL_FACE);
        GL11.glDisable(GL11.GL_SCISSOR_TEST);
        GL11.glEnable(GL11.GL_DEPTH_TEST);
        GL11.glDepthFunc(GL11.GL_LESS);
        GL11.glDepthMask(true);
        GL11.glClearDepth(1.0);
        GL11.glClearColor(0,0,0,1);
        GL11.glClear(GL11.GL_COLOR_BUFFER_BIT | GL11.GL_DEPTH_BUFFER_BIT);
        GL20.glUseProgram(program);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, source);
        int sampler = GL20.glGetUniformLocation(program, "tex");
        int z = GL20.glGetUniformLocation(program, "depthZ");
        int tint = GL20.glGetUniformLocation(program, "tint");
        if (sampler < 0 || z < 0 || tint < 0) throw new IllegalStateException("Shader uniforms unavailable");
        GL20.glUniform1i(sampler, 0);
        GL20.glUniform1f(z, -0.5f);
        GL20.glUniform1f(tint, 1f);
        GL11.glDrawArrays(GL11.GL_TRIANGLES, 0, 6);
        GL20.glUniform1f(z, 0.5f);
        GL20.glUniform1f(tint, 0f);
        GL11.glDrawArrays(GL11.GL_TRIANGLES, 0, 6);
        GL11.glFinish();
        verifyPixel(16,16,255,0,0);
        verifyPixel(48,16,0,255,0);
        verifyPixel(16,48,0,0,255);
        verifyPixel(48,48,255,255,0);
        if (GL11.glGetError() != GL11.GL_NO_ERROR)
            throw new IllegalStateException("OpenGL error after textured depth draw");
        System.out.println("Graphics stage: four quadrants and depth occlusion verified");

        // Present the verified offscreen scene on the real Android surface.
        GL30.glBindFramebuffer(GL30.GL_READ_FRAMEBUFFER, fbo);
        GL30.glBindFramebuffer(GL30.GL_DRAW_FRAMEBUFFER, 0);
        GL30.glBlitFramebuffer(0,0,64,64,0,0,320,240,GL11.GL_COLOR_BUFFER_BIT,GL11.GL_NEAREST);
        GL30.glBindFramebuffer(GL30.GL_FRAMEBUFFER, 0);
        GL11.glFinish();
        verifyPixel(80,60,255,0,0);
        verifyPixel(240,60,0,255,0);
        verifyPixel(80,180,0,0,255);
        verifyPixel(240,180,255,255,0);
        GLFW.glfwSwapBuffers(window);
        GLFW.glfwPollEvents();
        if (GL11.glGetError() != GL11.GL_NO_ERROR)
            throw new IllegalStateException("OpenGL error after framebuffer presentation");
        GL11.glDisable(GL11.GL_DEPTH_TEST);
        GL20.glUseProgram(0);
        GL30.glBindVertexArray(0);
        GL15.glBindBuffer(GL15.GL_ARRAY_BUFFER, 0);
        GL30.glDeleteFramebuffers(fbo);
        GL30.glDeleteRenderbuffers(depth);
        GL11.glDeleteTextures(source);
        GL11.glDeleteTextures(target);
        GL15.glDeleteBuffers(vbo);
        GL30.glDeleteVertexArrays(vao);
        GL20.glDeleteProgram(program);
        System.out.println("Graphics stage: framebuffer presentation verified");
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
