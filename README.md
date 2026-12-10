# Cheems Launcher 侧栏版 · 运行层迁移

本分支从 cheems.18 构建提交 0c35538 开始。cheems_ui 来自该版 Flutter 源码，沿用草原首页、侧栏、微软设备码登录和已有正版验证逻辑。Android 入口是 CheemsActivity，游戏在私有 :game 进程加载 Cheems 的 Java 21、GLFW 和 Android Surface 桥。构建只使用这里列入源码的模块。

当前目标为 Minecraft Java 1.21.1 原版。APK 使用单独的 win.cheems.migration 包名，便于与稳定版并排验证。两者的账号缓存、存档和游戏文件各自在应用私有目录。稳定版的 Forge、NeoForge 等实例与 Mod 加载能力仍需迁移。

构建步骤与测试见 .github/workflows/sidebar.yml。该构建需要 Cheems 注册的公共客户端 ID。运行时组件来源与许可证随各 ABI 的资源包提供。
