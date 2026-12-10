# Cheems 独立版

第一阶段提供独立 Android 首页。应用包名为 `win.cheems.independent`，通过 Android 私有目录与 .18 隔离。当前 APK 为纯 Java 字节码，兼容 ARM64，无原生库。

使用 JDK 17、Gradle 8.9 和 Android SDK 35 运行 `gradle :app:assembleDebug`。CI 会核对运行依赖、安装 APK、冷启动首页并保存截图。

## 依赖盘点

本阶段仅使用 Android 平台 API。旧版的正版登录、文件校验、实例管理和 Mod 下载逻辑是后续独立审查的候选。FCL 宿主、生成自 FCL 的输入模块和其他启动器的 JVM 桥接需要独立实现。下一阶段在自有宿主加载 Java 21 并运行一个可验证的小程序。
