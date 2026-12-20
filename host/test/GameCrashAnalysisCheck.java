package win.cheems.independent;

public final class GameCrashAnalysisCheck {
    public static void main(String[] args) {
        assert GameCrashAnalysis.fromLog("java.lang.OutOfMemoryError: Java heap space") == GameCrashAnalysis.MEMORY;
        assert GameCrashAnalysis.fromLog("java.lang.UnsupportedClassVersionError") == GameCrashAnalysis.JAVA_VERSION;
        assert GameCrashAnalysis.fromLog("java.util.zip.ZipException: zip END header not found") == GameCrashAnalysis.GAME_FILES;
        assert GameCrashAnalysis.fromLog("GLFW error 65542: could not initialize") == GameCrashAnalysis.GRAPHICS;
        assert GameCrashAnalysis.fromLog("RuntimeException: Failed to load required shader programs:") == GameCrashAnalysis.GRAPHICS;
        assert GameCrashAnalysis.fromLog("java.lang.UnsatisfiedLinkError: failed to load liblwjgl_opengl.so")
                == GameCrashAnalysis.NATIVE_LIBRARY;
        assert GameCrashAnalysis.fromLog("java.lang.UnsatisfiedLinkError: unable to load flite") == null;
        assert GameCrashAnalysis.fromLog("Incompatible Java and native library versions detected") == null;
        assert GameCrashAnalysis.fromLog("net.minecraftforge.common.util.EnumHelper.newConstructorAccessor is null") == GameCrashAnalysis.FORGE_ENUM;
        assert GameCrashAnalysis.fromLog("net.minecraftforge.common.util.EnumHelper") == null;
        assert GameCrashAnalysis.fromLog("Mod resolution failed") == GameCrashAnalysis.MOD_DEPENDENCY;
        assert GameCrashAnalysis.fromLog("Missing or unsupported mandatory dependencies:") == GameCrashAnalysis.MOD_DEPENDENCY;
        assert GameCrashAnalysis.fromLog("net.irisshaders.iris.gl.shader.ShaderCompileException") == GameCrashAnalysis.SHADER_PACK;
        assert GameCrashAnalysis.fromLog("Loaded shader pack") == null;
        assert GameCrashAnalysis.fromLog("ShaderCompileException") == null;
        String secret = "access_token=test-private-value";
        assert !GameCrashAnalysis.fromLog("java.lang.OutOfMemoryError " + secret).report().contains(secret);
    }
}
