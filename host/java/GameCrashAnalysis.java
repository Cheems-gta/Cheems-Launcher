package win.cheems.independent;

import java.util.regex.Pattern;

enum GameCrashAnalysis {
    MEMORY("Java 内存分配失败", "先关闭占用内存的应用，再启动游戏。若仍退出，请复制诊断。"),
    JAVA_VERSION("客户端或库需要不同版本的 Java", "检查所选游戏版本是否受所选 Java 运行环境支持。"),
    GAME_FILES("游戏归档文件无法读取", "回到该版本的下载页重新校验游戏文件。已通过校验的文件会继续使用。"),
    FORGE_ENUM("旧版 Forge 初始化失败（EnumHelper）", "Forge 调用的 Java 接口不可用。请保留存档并复制诊断，无需反复导入 Mod。"),
    FORGE_DUPLICATE("Forge 检测到重复模组", "请在「管理 Mod」检查同一模组的多个版本。"),
    MOD_DEPENDENCY("模组缺少依赖或版本不兼容", "在「本地 Mod → 管理 Mod」停用最近添加的模组，核对游戏版本、加载器和前置模组。停用会保留文件。"),
    SHADER_PACK("光影包加载或编译失败", "在「管理光影」选择当前实例并关闭光影。若仍无法启动，请在「管理 Mod」停用对应的光影模组。"),
    GRAPHICS("图形窗口或着色器初始化失败", "在设置里为此版本切换低分辨率兼容模式，再启动一次。"),
    NATIVE_LIBRARY("游戏所需的原生库加载失败", "复制诊断以核对设备架构、内存页大小和加载阶段。");

    private static final Pattern REQUIRED_NATIVE = Pattern.compile(
            "UnsatisfiedLinkError[^\\r\\n]*(?:lib(?:lwjgl|glfw|mobileglues|openal)[a-z_]*\\.so|JNI_CreateJavaVM)",
            Pattern.CASE_INSENSITIVE);
    final String label;
    final String action;

    GameCrashAnalysis(String label, String action) {
        this.label = label;
        this.action = action;
    }

    static GameCrashAnalysis fromLog(String log) {
        if (log.contains("java.lang.OutOfMemoryError")
                || log.contains("The system is out of physical RAM or swap space")) return MEMORY;
        if (log.contains("net.minecraftforge.common.util.EnumHelper") &&
                (log.contains("newConstructorAccessor") || log.contains("Could not find constructor for Enum"))) return FORGE_ENUM;
        if (log.contains("UnsupportedClassVersionError")) return JAVA_VERSION;
        if (log.contains("ZipException: zip END header not found")
                || log.contains("ZipException: invalid LOC header")) return GAME_FILES;
        if (log.contains("net.minecraftforge.fml.common.DuplicateModsFoundException")) return FORGE_DUPLICATE;
        if (log.contains("net.minecraftforge.fml.common.MissingModsException")
                || log.contains("Incompatible mods found!") || log.contains("Mod resolution failed")
                || log.contains("Missing or unsupported mandatory dependencies")
                || log.contains("Missing mandatory dependencies")
                || log.contains("ModSolvingException")) return MOD_DEPENDENCY;
        if (log.contains("Failed to load shaderpack") || log.contains("Failed to load shader pack")
                || log.contains("ShaderCompileException") && (log.contains("irisshaders") || log.contains("oculus")))
            return SHADER_PACK;
        if (log.contains("GLFW error 65542") || log.contains("GLFW error 65543")
                || log.contains("Failed to load required shader programs")
                || log.contains("Failed to create window") && log.contains("GLFW error")
                || log.contains("Could not compile shader") && log.contains("Rendering overlay")) return GRAPHICS;
        if (REQUIRED_NATIVE.matcher(log).find()) return NATIVE_LIBRARY;
        return null;
    }

    String report() {
        return "\n游戏日志线索 · " + label + "\n" + action;
    }
}
