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

f02eae1 的 1.3.9.25-core.1 使用调试证书。以下为已停用的旧包历史记录，当前交付包见后文。

| ABI | SHA-256 |
|---|---|
| arm64-v8a | cfa6b5fb43f76247a2315ab7e8e0d3c8e973cd10444697e184f443efe7bc013e |
| x86_64 | 65721a93936a951d8b9b59381fda97594b2b816311435849bbb875d7f5b80e20 |

用 GitHub 归档的完整 JVM 运行包再次下载及安装，运行 `python3 audit/coretest/verify_assets.py 测试根目录`。Mojang 本次官方元数据 SHA-1 为 46a0d7e24a0c94496e0390bbe6e6c416d1ee16be，索引 17 为 d58c0e6c86f5a4303bf7b25844021c5c8daf00be，客户端为 30c73b1c5da787909b2f73340419fdf13b9def88。内置元数据 0614beae96a61922fc396c3f51a5f9b46895ba6c 引用的索引修订不同，不应用其哈希检查另一份清单。两份元数据差异本身不足以证明安卓启动失败的原因。

## core.2 实例路径修复

[core.1 复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53056018959)在 Android API 37 x86_64 的原版和 Fabric 组都捕获到 `Invalid instance path`，调用栈为 InstanceRoute.bind 第 31 行到 child 第 23 行。此前进程在 Java 游戏启动前就中断。模拟器日志未显示系统路径的两个字符串，根因用别名根目录在主机上复现到同一调用栈。9fc517f 先规范化系统提供的私有根目录，再逐级校验子路径。拒绝实例子目录和路由文件中的符号链接，保留 Mod、配置和存档。通过 `bash integration/android/test-route.sh` 复测。fd0ce50 固定测试构建来源和 SHA，要求 Iris 日志明确记录启用指定光影包。

1a98223 新增 `python3 audit/coretest/native.py APK文件 ABI`。它读取 ELF 载入段和 DT_NEEDED。初次覆盖 APK 的 lib/ 和内嵌 JRE，后续增加了每种 ABI 的 24 个 JNA 和 LWJGL 原生文件。最后一列含 Android 系统提供的库，不代表找不到文件。未验证 Android linker 命名空间、设备 GPU 驱动、ZIP 对齐、运行中动态加载或 16 KiB 兼容模式。Mesa、Zink 和 Turnip 等依赖中的 libcutils、libhardware 与 libsync 需按设备确认。

### Linux x86_64 独立验证

在独立目录使用工作流生成的 HMCLCore.jar 和完整依赖，官方限时模式，不使用用户账号。资源比对运行 `python3 audit/coretest/verify_assets.py 目录 --mode vanilla` 或 `--mode iris`。两组均实测校验客户端、索引和 3890 份资源，原版目录没有 Mod，光影组额外复核三个实际文件的长度与 SHA-512。Mesa 25.0.7、llvmpipe、OpenGL 4.5、JDK 21，960×540，视距 5。
- 光影组 2026-12-31 23:37:59 UTC 进入，23:39:04 保存，23:39:40 再次进入，23:40:24 再保存。截图 terrain、renderer、lighting、rejoin 对应地形、调试信息、光照及重新进入。软件渲染帧率低，存在 fogMix 等警告。没有逐项验收水体、全部光影效果或 Android L4。
- 原版组 2027-01-01 02:38:50 UTC 进入，02:39:22 日志显示全部维度已保存。首次截图 vanilla.png 只有天空和 HUD，保留这一异常。原版也有 Sampler2 和会话服务请求失败记录。重新启动 JVM 后于 02:41:33 重进同一存档，02:43:09 再次保存完成。三帧 replay-1 至 replay-3 间隔 18 秒，均能看到地形、树木和天空。尚不能区分首次截图采集过早和首次加载渲染异常。

### 测试包 1.3.9.25-core.2

[构建 53076155017](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53076155017)，提交 9fc517f0cdfe46bafb08ed1c287c93893c0d23ec，版本号 1431，应用 ID 为 win.cheems.launcher.coretest。用新调试证书签名，和正式版独立安装，不承诺可覆盖其他实验包。两份 APK 均通过 apksigner、包名、构建编号、架构、DEX、内嵌 Java 和 LWJGL 检查。下载后复核 GitHub 归档摘要与 APK 摘要。

| ABI | SHA-256 | 4 KiB 合格 ELF | 16 KiB 合格 ELF |
|---|---|---|---|
| arm64-v8a | 701e6232263148a0a889431113b4b721799ca0387d02e9b55c95b524ef35aa09 | 193/193 | 51/193 |
| x86_64 | ff433f7a61f387113c54812365f724015a6bbf3d82721d86905e9d2ed12d9b6c | 192/192 | 12/192 |

两种架构的 JRE 17、21、25 的 libjli.so 和 libjvm.so 均未达到 16 KiB 载入段对齐要求。未通过 16 KiB 验收。用户原始记录是 4096 字节页，这一发现不能定为该次退出原因。详见验证归档两份 native.csv。

### Android x86_64 回归

[启动复测 53076216331](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53076216331) 使用 API 37 Google APIs，SwiftShader，6 GiB 模拟内存，1920×1080 实际截图。新建一次性模拟器，通过 Dart 安装器预置文件，使用隔离测试档案从 Cheems 首页选取官方限时入口并点击开始游戏。未模拟用户的个人账号与完整授权流程，未覆盖手机网络下载。两组都通过启动阶段，截图及日志相互印证。未再出现旧的实例路径异常。

- 原版 02:43:49 UTC 记录声音引擎启动、纹理图集创建，最终截图为原版主菜单。
- Fabric 0.16.14、Iris 1.8.8、Sodium 0.6.13 使用 Android JRE 21 和 LWJGL 3.3.3-snapshot。02:43:44 UTC 记录启用 miniature-shader-2.19.zip，02:43:54 启动声音引擎，02:43:55 创建主世界管线，最终截图为 Modded 主菜单。
- 实际渲染后端为 NG-GL4ES / Krypton Wrapper 0.4.5。SwiftShader 暴露 GLES 3.0，低于后端建议的 3.1。仍有 Sampler2 警告、authlib-injector 更新失败、初次启动未找到按钮样式与部分背景文件等日志。未据此修改微软登录或更新服务。
- Cacio 旧版和 17+ 的 Toolkit 与 GraphicsEnvironment、17+ 的 Java agent 已在两份 APK 内查验。每份包的 JNA 和 LWJGL 原生文件按 ABI 检查，逐项记录在 abi.log 和 native.csv。额外提取包内 FCL 第三方列表、许可证、独立 HMCLCore 依赖文件校验和到验证包，供进一步审查。

### Android 世界内结果

[运行 53077788011](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53077788011) 由 ed55bca 在临时 API 37 模拟器运行。自动化以系统点击触发游戏进入、暂停及保存退出。对主菜单无响应时允许重试鼠标事件，不能据此证明纯触控、多指和摇杆已全部通过。三帧世界截图间隔约 19 秒，只有一次进世界和保存，尚未在 Android 上重进存档。服务器时间 UTC。

|同一 core.2 APK|进入世界|保存完成|画面复核|
|---|---|---|---|
|原版|02:51:34|02:52:58|可见草地、树叶、树干、手、摇杆和快捷栏，未验收所有地貌、实体或水体|
|Fabric + Iris + Sodium + Miniature，NG-GL4ES|02:52:14|02:53:47|失败。02:50:49 选中光影包，02:52:15 再建主世界管线，三帧均缺地形，只有天空、少量粒子和 HUD|

该次 CI 仅按日志判定进入和保存，所以呈绿色。不能推断光影生效或 ARM64 可玩。56fb7a7 给后续工作流加了有限的空白检测。运行 `python3 audit/coretest/check_world.py 截图目录`，用此前人工标记的两组三帧做回放。取下半屏避开操作区的两个 270×160 区域，灰度差至少 12 视为边缘。按这一批样本选用 1% 阈值，三帧两个区域均低于该值时拒绝。原版边缘占比约 21% 至 42%，Iris 组为 0 至 0.89%。此检测仅能拦截这类严重缺失，不能识别错误材质、光照、其他场景或证明通过。证据位于 world-vanilla 和 world-iris 的 visual.json、game-filtered.log 和 PNG。已保留失败样本及原 560 项记录。

f0e48bc 在测试端为 FCL v1 插件接口制作独立的无代码 x86_64 渲染插件。使用 [Zalith Launcher 2 指定提交](https://github.com/ZalithLauncher/ZalithLauncher2/tree/38c3e644389bd7f6659ec62c0234910e9d63f768/ZalithLauncher/src/main/jniLibs) 的 libOSMesa_8.so，采用此前 runtime/stage-graphics.sh 同一 SHA-256，附带 Mesa 许可和来源。仅在一次性模拟器上给指定 Fabric 修订设置 rendererOverrides。软渲染组另用了兼容分辨率、4 区块视距和 5 区块模拟距离，不视作单变量因果实验。没有更换光影包或屏蔽编译错误。此插件不在手机 APK 内。

### Softpipe 对照

[首次测试 53078894148](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53078894148) 记录 `OpenGL Renderer: softpipe`，Mesa 23.0.4，OpenGL 3.3 Compatibility Profile。03:01:56 UTC 选中 Miniature，03:03:19 加入世界。三帧 world-softpipe 截图均有近处树叶、方块、天空和玩家手，初步排除该场景下整片地形为空的现象，视野受到近处树叶遮挡。可见 fogMix 使用前未初始化和云层 uniform 警告。没有确认水体、阴影及帧率达标。

这次自动化最终失败。03:04:36 日志记录暂停，截图 last.png 仍在暂停菜单。启用兼容分辨率后，截图中「保存并退出」中心从原版测试的 y=736 移到 y=782，旧操作坐标落在按钮之外。未取得所有维度保存完成的记录。3ec1145 只调整测试步骤，增加转动视角、暂停等待和针对该分辨率的点击，不放宽成功条件。

[Softpipe 复测 53080063238](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53080063238) 成功完成进世界及保存步骤。仍使用 9fc517f 对应的 core.2 与独立渲染插件，未替换正式版。03:14:07 UTC 记录 softpipe，03:14:08 启用 Miniature，03:15:50 加入世界，03:16:17 重新建立主世界渲染管线，03:17:18 暂停，03:17:54 全部维度保存完成。CI 与本地重算的三张图片 SHA-256 和边缘指标一致。见 world-softpipe-retest。
- 截图 0 以天空为主，右侧有少量树叶。滑动视角后截图 1、2 能辨认草地、树干、树叶、云层、玩家手及快捷栏。可见地形在分帧加载，画面左侧仍不完整。暂停截图时菜单尚未显示，保存完成由服务器日志确认。仍有明显操作延迟和 fogMix、云层 uniform 警告。
- 该组仅证明 x86_64 模拟器实验配置可以加载该组合并显示部分地形。未证明水体、实体、阴影、全部区块、同档重开、持续游玩、ARM64 真机或其他 GPU 正常。没有据此提升兼容性等级。软渲染插件不能在 ARM64 APK 中直接使用。独立 APK 的默认 NG-GL4ES 路径仍有缺地形记录。
- 后续工作流恢复原版、默认 Iris 和 Softpipe 三个对照组。回退测试不影响 core.2。新建一次性实例，不把插件强制设为全局默认，不迁移用户存档。正式分支、旧运行实现、更新流程、账号绑定及已有 560 条数据均保留。
