# Cheems 独立版

0.9 开发版面向 64 位 Android，使用 Cheems 的首页、触屏控制、游戏进程和窗口适配层。APK 包含适配 Android 的 OpenJDK 21、LWJGL 原生库和 MobileGlues。游戏文件由启动器按 Mojang 的 Minecraft Java 版 1.21.1 清单下载并校验。

## 在手机上启动

1. 安装独立版 APK，打开后等待首页显示「运行组件已就绪」。
2. 点「微软正版登录」，在微软页面授权后返回 Cheems，等到显示 Java 版角色名。
3. 点「下载正版游戏文件」。出现「文件和账号已就绪」后点「开始游戏」。

当前启动配置为原版。游戏内左侧摇杆控制方向，滑动空白处转动视角，疾跑按钮在按住时发送疾跑键。Mod 中心可管理文件，加载 Mod 需要相应的加载器。

## 构建与验证

独立 Android 工作流为 ARM64 和 x86_64 打包运行组件，使用 JDK 17、Gradle 8.9 和 Android SDK 35 构建 APK。微软登录使用仓库变量 `CHEEMS_MICROSOFT_CLIENT_ID` 指定的公共客户端。在开发机上完整构建时，按 [.github/workflows/independent.yml](.github/workflows/independent.yml) 先生成两个架构的资源包，再运行 Gradle。

CI 在全新 x86_64 安卓模拟器验证冷启动与解包。独立运行时测试检查 OpenGL 绘制、GLFW 输入回调以及官方客户端主函数入口。正版账号进入主菜单、创建世界和保存退出仍需在设备上验证。
