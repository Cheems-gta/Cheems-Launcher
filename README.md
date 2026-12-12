# Cheems Launcher · cheems.25.1 独立运行层测试版

本分支从 [cheems.24 对照版本](https://github.com/Cheems-gta/Cheems-Launcher/tree/3c39a7942eedaa6c1bfb0694c96f5a0a578ea206) 分出，使用 cheems.23 的独立运行路径。测试包名为 `win.cheems.launcher.autonomous`，可与基线并存。保留旧版与存档，两个应用不自动迁移游戏文件、正版档案或按键设置。清除数据或卸载会删除本应用的私有存档。

## 使用

1. 首次阅读 Cheems 用户协议和隐私政策。选择「离线登录」可创建和选择本地档案。在本应用完成一次微软账号的 Java 版所有权验证后，昵称沿用该正版玩家 ID，支持断网完整单人游戏。未验证时可以保存昵称，不会自动进入试玩。首页另有「官方试玩」入口，仅对当前会话有效。两种离线方式都禁用多人和聊天。退出账号会移除缓存授权。在线多人需要有效的微软会话和账号权限。
2. 先联网下载游戏文件。优先选择 1.21.1 原版。白名单还有 1.20.6 和 1.21.4，均使用 Java 21。APK 不含 Minecraft 客户端或游戏资产。
3. 在首页进入「本地 Mod」，联网点击「准备并启用 Fabric」缓存 1.21.1 的加载器。以后可直接断网导入 JAR、管理 Mod 和启动。可点加载器按钮切回原版。原版存档位于应用私有 files/instances/1.21.1，Fabric 使用同级的 1.21.1-fabric 和其中的 mods 文件夹。下载中心的「管理 Mod」可移除文件。只运行来源可信的模组。其他加载器的文件可单独保存，不能直接在 Fabric 中运行。ProjectE 的 NeoForge 版本也受此限制。

## 构建和边界

使用 [独立构建工作流](.github/workflows/autonomy.yml)。在 Linux 上准备 JDK 21、Flutter 3.50.1、Android SDK 和 NDK。设置 ANDROID_NDK_HOME、RUNNER_TEMP 和注册应用的公开 CHEEMS_MICROSOFT_CLIENT_ID。运行以下命令，目标必须是新目录。CI 使用 Android 开发证书。不同构建的证书可能不同。

```bash
bash host/build.sh "$RUNNER_TEMP/app"
python3 host/verify-apk.py "$RUNNER_TEMP/app/build/app/outputs/flutter-apk/app-release.apk"
```

| 范围 | 实现与检查位置 |
| --- | --- |
| 版本、下载与账号 | cheems_ui/lib 内的 catalog、game_install、launch_preflight、browser_sign_in、microsoft_auth。启动前校验元数据、客户端及依赖。 |
| 启动核心 | [上游 HMCLCore 的参数及运算规则子集](host/hmcl/README.md)，由 LaunchArguments 调用。未引入桌面启动器全套服务。 |
| Android 与 Java | CheemsActivity 通过一次性同 UID Binder 将参数交给独立的 :game 进程。RuntimeStore 校验按 ABI 打包的 SHA-256，暂存解包并保留可恢复副本。bridge.c 调用 JNI_CreateJavaVM。 |
| 渲染与输入 | SurfaceView、window.c、GLFW 3.4 Null 平台适配、LWJGL 3.3.3、MobileGlues。GameControls 将触屏事件排入游戏线程队列。Surface 销毁时会请求关闭窗口，暂未实现同一游戏会话的热重绑。 |
| 诊断 | GameExitReport、GameCrashAnalysis、NativeCrashTrace 结合启动阶段、堆上限、Android 退出记录和可读取的崩溃线程。 |
| FCL 边界 | stability 目录及旧工作流只供历史对照。旧 Flutter 平台通道文件归档在 stability/legacy-ui，独立构建不读取它们。编辑器保留 FCL JSON 按键导入和样式字段。检查脚本核验 DEX、Flutter、资源及两个运行包内的已知标记，无法单靠字符串证明所有源码的来源。 |

Java 8、17、25、其他加载器和原基线的所有渲染器尚未迁移。Android 37 模拟器结果只适用于相应 CPU 架构和测试档案。不能据此判断 ARM64 手机上原生状态 6 的具体根因。

## 许可

见 [GPL-3.0](LICENSE) 和 [HMCL 上游附加条款](host/hmcl/LICENSE)。构建保留 HMCL 作者声明、JNA 授权及运行包中的第三方许可证。OpenJDK Android 来自 [AngelAuraMC](https://github.com/AngelAuraMC/angelauramc-openjdk-build)，图形和音频库来自 [固定提交的 Amethyst 组件](https://github.com/AngelAuraMC/Amethyst-Android/tree/9423d6054115767b56de7ed0b83ed18fc1eba3c2)，另见 [GLFW 构建与修改](runtime/build-glfw.sh)、[依赖校验](runtime/stage-graphics.sh) 和 [Fabric 运行时文件清单](cheems_ui/lib/fabric.dart)。应用与 Mojang 或 Microsoft 无隶属关系。
