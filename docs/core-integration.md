# Cheems 核心集成实验

## 决策与回退
仅在 [cheems-core-integration](https://github.com/Cheems-gta/Cheems-Launcher/tree/cheems-core-integration) 集成。正式基线 cheems-loaders-39-25 仍在 f7ae8c64e3cc090c67b76606eba8a419be0ce564。未改正式版、更新系统和账号绑定。测试包 win.cheems.launcher.coretest 使用独立目录和临时调试证书，不覆盖正式应用。回退可直接切回基线分支。
## 已落地
- 23cc34a、122cb95、bcd4d86 集成上游 HMCLCore 6285800929141c1bdb559804e832ab5467e6d3f8 及其 Gradle 依赖，使用完整仓库、下载管理器和 DefaultLauncher。真实安装定位并修正 FetchTask 在初始化 CacheRepository 之前捕获空索引的问题，绑定同一目录的下载缓存并显式传入 Java 路径。
- ae44e5c、f02eae1 使用校验过的 FCL 源码、补丁、构建脚本和 JNI。保留 Cheems Flutter UI，接入 Android 版 DefaultLauncher、FCLauncher、FCLBridge、RendererManager、ZipFileSystem、LWJGL、jre_launcher.c。实例映射复用已有资源，保留 Mod 和存档。
- 桌面版依赖 JavaFX、java.desktop 和 jdk.attach，尚不能直接运行在 ART。Android 端仍使用 FCL 的 HMCL 移植核心。保留 Cheems 原微软授权交接。禁止把桌面版验证算成安卓验收。
## 验证
- [JVM 工作流](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52967846287) 与本地 181 项测试通过。Linux x86_64、Temurin 21、Mesa llvmpipe OpenGL 4.5 实际安装 1.21.1 与 Fabric 0.16.14，校验 3890 份资源。通过官方限时入口进入世界，看到地形、树影和调试界面中的 SodiumRenderer、Iris Shadow info。Iris 1.8.8、Sodium 0.6.13、Miniature 2.19。首次进入 12:56:04 UTC，保存完成 12:58:16，再次进入 12:59:07，再保存 12:59:51。软件渲染约 1 FPS，出现 fogMix 未初始化、Sampler2、云层 uniform、掉刻和 Yggdrasil 公钥请求失败记录。
- [双 ABI 构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52966919807) 通过签名、DEX、ZIP 和 ELF 检查。8、17、21、25 都有对应架构的 libjli 和 libjvm。两套 LWJGL 3 资源均含 GLFW 和传统 Display 类。GL4ES、NG-GL4ES、Mesa/Zink、MobileGlues、ANGLE、ARM64 Turnip 已打包。VirGL 只有桥接，服务端缺失。
- [首轮 Android 模拟器](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52967131063) 的原版和光影组均在点击开始后停在首页，未看到引擎日志。86ed1f2 增加即时截图和启动日志采集，继续定位。
## 待验收
ARM64 真机、真实微软账号、离线全流程、触控及长时间稳定性均未验收。保留旧实现和全部兼容性记录，不发布正式版。

## 复现
1. JDK 21 环境检出 [HMCL](https://github.com/HMCL-dev/HMCL/tree/6285800929141c1bdb559804e832ab5467e6d3f8) 到一次性目录 upstream。运行 `xvfb-run -a bash integration/hmcl/build.sh upstream`，产物为 upstream/HMCLCore/build/cheems-runtime。保留完整 Gradle 依赖与 bootstrap 子项目。不同实例根目录分进程使用，避免全局缓存串用。
2. Linux 显示环境使用 `bash integration/hmcl/smoke.sh upstream/HMCLCore/build/cheems-runtime /tmp/cheems-new-test fabric`。最后一项可换为 vanilla。目录必须未创建。自动脚本仅检查引擎启动标志，进入世界须另行操作。复测延长观察时间至 650 秒，使用 960×540、视距与模拟距离 5、最大 30 FPS、1536 MiB Java 堆和 -XX:TieredStopAtLevel=1，仅限桌面试验。
3. Android 按 [core-lab.yml](../.github/workflows/core-lab.yml) 取 0c355388a69df01cac6dccb95d2a41f5f8ccbcda 的源码归档，校验 SHA-256 ebea9fd13aef81231be360608ce4c9b5b298be5f10fb47a603891b8f8a548892。执行 stability/prepare.sh，再对一次性源码运行 integration/android/overlay.py，保留原 Gradle、CMake、运行库、LWJGL 和 JNI 补丁。不得发布展开目录中的签名文件。
4. Flutter 经 win.cheems/fcl 调用 CheemsActivity，InstanceRoute 绑定 files/instances。会话由一次性 Binder 交给 GameBootstrap，调用 LauncherHelper、Android DefaultLauncher 和 FCLauncher。使用 FCLBridge、jre_launcher.c 及 EGL 适配。运行 `bash integration/android/test-route.sh` 检查原版、Fabric 修订、非法路径、Mod、存档和配置隔离。用 `python3 audit/coretest/archive.py 文件.apk arm64-v8a` 或 x86_64 验证包内架构。

## 许可证及边界
- HMCL 为 GPL-3.0-or-later 及附加条款，FCL 为 GPL-3.0，保留版权、名称区分和原许可。OpenJDK、Cacio 及 ZipFS 以各文件的版权许可为准，包括 GPL-2.0 + Classpath Exception。
- LWJGL 使用 BSD-3-Clause，GLFW 使用 zlib/libpng。3.3.3 与 3.4.1 均带传统 Display 兼容类，旧游戏路径采用 LWJGLX，未单独引入第二套 LWJGL 2。OpenAL Soft 为 LGPL-2.1，JNA 为 Apache-2.0 或 LGPL-2.1。
- Mesa、GL4ES、NG-GL4ES、ANGLE、MobileGlues 见 FCL 第三方清单，涉及 MIT、BSD-3-Clause、LGPL-2.1。Turnip 仅 ARM64。Terracotta 在 FCL 清单标注 AGPL-3.0，未替换 Making 或验证联机。预编译组件重分发及对应源码仍须复核。
- 已复用 FCL 内的 Pojav 组件，未强行混装 Zalith 或另一套 Pojav 运行后端。未移植 Prism 和 PCL SE 的桌面专有模块。测试包未包含额外下载的游戏、Iris、Sodium 或光影包。独立测试包内 Flutter 仍显示基础版本 39.25，请以 Android 包名和构建编号区分。

## 构建清单及复核

f02eae1 的 1.3.9.25-core.1 使用调试证书。两份 APK 的包内容、签名信息、运行库及 SHA-256 记录在交付验证包。

| ABI | SHA-256 |
|---|---|
| arm64-v8a | cfa6b5fb43f76247a2315ab7e8e0d3c8e973cd10444697e184f443efe7bc013e |
| x86_64 | 65721a93936a951d8b9b59381fda97594b2b816311435849bbb875d7f5b80e20 |

用 GitHub 归档的完整 JVM 运行包再次下载及安装，运行 `python3 audit/coretest/verify_assets.py 测试根目录`。Mojang 本次官方元数据 SHA-1 为 46a0d7e24a0c94496e0390bbe6e6c416d1ee16be，索引 17 为 d58c0e6c86f5a4303bf7b25844021c5c8daf00be，客户端为 30c73b1c5da787909b2f73340419fdf13b9def88。内置元数据 0614beae96a61922fc396c3f51a5f9b46895ba6c 引用的索引修订不同，不应用其哈希检查另一份清单。两份元数据差异本身不足以证明安卓启动失败的原因。
