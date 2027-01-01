# Cheems Android 核心测试记录

本轮只在 cheems-core-integration 上工作。回退点 95d0c5a，正式版 cheems-loaders-39-25 保持 f7ae8c64e3cc090c67b76606eba8a419be0ce564。独立安装包 win.cheems.launcher.coretest 使用临时调试证书，不覆盖正式版，未发布到 Gitee 或应用内更新。未验证实验包跨次构建的覆盖安装。

## 上游核心接入范围

- [core.3 构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53082439358) 对应 1c935be，构建号 1432。上游版本 HMCL-dev/HMCL 6285800929141c1bdb559804e832ab5467e6d3f8。复用 [此前生成并测试的运行包](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52967846287)。构建时将 33 个文件逐项与 integration/android/jvm/HMCLCore-jars.sha256 对比。APK 另外带两个引导和适配 JAR。启动时在应用私有缓存校验并提取。
- Flutter → CheemsActivity → FCL 的 Android DefaultLauncher → FCLauncher → 内置 OpenJDK → mio.Wrapper → AndroidEntry → 独立类加载器内的上游 HMCLCore → 游戏入口。游戏参数只交给游戏，由 HMCLCore 从版本元数据解析入口。上游 DefaultGameRepositorySnapshot、LaunchManifestNormalizer、GameComponentAnalyzer 执行版本解析、库规范化、组件分析和 Java 条件检查。入口不一致时终止。JVM 依赖不加入游戏的 Mod 搜索路径。真实 Android 日志包含 CheemsHMCL resolved upstream=62858009。
- 上游调用发生在 Java 21 及以上的游戏 JVM。本次只运行了 Java 21。FCL 先处理继承和补丁，Android 仍由其 HMCL 移植版管理安装、下载、游戏类路径、参数与 JNI。保留 Cheems 微软授权。Java 8/17 沿用原路径。JavaFX 桌面图形库不能直接作为 Android 图形库使用，内嵌 JRE 21 没有 jdk.attach。没有验证完整桌面服务在 Android 上可用，也没有移除旧实现。
- 两种架构均从 [Zalith Launcher 2 固定提交](https://github.com/ZalithLauncher/ZalithLauncher2/tree/38c3e644389bd7f6659ec62c0234910e9d63f768/ZalithLauncher/src/main/jniLibs) 取得原始 Mesa 23.0.4 库，打包前后对比 SHA-256。FCL 的 RendererManager 和 custom_gallium 负责接入。1.21.1 在图形设置选择 Mesa Softpipe，使用 CPU 和兼容分辨率。不会自动强制切换所有配置。测试预置该选项，未手点验证设置界面。
- 使用原版和 Fabric 的上游原始清单及已解析的清单在主机进行四组核对。限制到 Android JRE 21 所列的模块后，正确入口全部返回，错配入口全部被拒绝。主机测试不替代安卓运行。

## core.3 模拟器

[工作流 53082574066](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53082574066) 为 x86_64 Google APIs 模拟器。均使用独立的新目录、官方限时模式和预置的校验资源。没有读取个人账号或正式实例。世界时间采用日志 UTC。

|环境及组合|实际结果|
|---|---|
|API 37，4 KiB，原版 1.21.1|上游解析 97 个库，03:44:03 进入，03:45:32 保存。三帧可见林地、树叶和天空|
|API 37，4 KiB，Fabric 0.16.14 无外加 Mod|解析 105 个库，03:44:59 进入，03:46:27 保存。三帧可见草地及树木|
|API 37，两组 Iris|模拟器初始化时 ADB 连接关闭，未运行游戏|
|API 35，16 KiB，原版|实测 getconf PAGE_SIZE 返回 16384。APK 可安装并显示首页，游戏进程 5169 在加载 libfcl.so 时报 empty/missing DT_HASH/DT_GNU_HASH。另有 Google 服务进程独立信号，未将其算成游戏崩溃|

## core.4 变更

[首次构建 53111124484](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53111124484) 使用 9f788c1。为 NDK 27 启用 ANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES。ByteHook 1.1.2 和 ShadowHook 2.0.1 的 AAR 元数据要求编译 SDK 37，项目为 36，首次构建因此失败。关联的两批测试被阻断，不计游戏结果。[重新构建 53111847822](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53111847822) 的 25d22e6 改用 ByteHook、ShadowHook 1.1.1，两者均为 MIT。保留预编译件原样。签名、ZIP 对齐、PT_LOAD 对齐和实际启动分别审计。native.csv 记录每个 ABI 的库、直接依赖与对齐。系统提供的共享库也可能出现在最后一列。16 KiB 验收要求游戏进程实际运行，不能只检查 zipalign 或启动器首页。

## 账号和设备限制

- Cheems 在模拟传输上验证 20 项测试，包括授权轮询、TLS 错误、PKCE、XSTS、所有权和玩家档案。另对比了微软消费者 OpenID 公开元数据中的授权、设备码和令牌端点。[fa1be98 的独立测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53112226194/job/164468511007) 在 Linux 上使用当前项目配置和真实 MicrosoftAuth.beginDevice 请求微软 XboxLive.signin 设备授权。微软返回的数据通过客户端校验。未记录设备码，没有发起令牌轮询。没有真实用户授权交互，不能推断真实登录或多人游戏通过。
- 当前环境没有连接 ARM64 手机、硬件 GPU 或可用的真机平台。ADB 只用于 GitHub 上的一次性 x86_64 模拟器。audit/coretest/device_evidence.py 在已连接调试包的情况下可只读采集设备页大小、ABI、实际渲染器族及关键阶段，不保存完整日志或账号。仅识别硬件名称仍不足以判定加速和画面正常。
- 39.25 基线的八个更新相关文件已经通过 audit/loader_matrix/check_update.py。没有修改正式分支、用户存档或升级通道，没有把模拟器结果提升为真机兼容等级。

## core.4 构建追踪和限制

- 25d22e6 的 ARM64 作业成功。x86_64 配置 CMake 报 CXX1210，原因是 ShadowHook 1.1.1 仅发布 ARM 原生库。对应的模拟器作业按依赖取消。3b5630a 仅在 x86_64 去除这项传递依赖。FCL 通过 C 函数启动 ByteHook，x86_64 的 ByteHook 无需链接 ShadowHook。ARM64 的 ByteHook 有 DT_NEEDED，仍保留它。检查见 integration/android/audit.py。此调整仅适用于当前使用 C 接口的链路，后续使用 ByteHook 的 Java 包装时仍需确认类依赖。
- 新的 [构建 53112860507](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53112860507) 使用 3b5630a。测试 [53112881544](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53112881544) 使用 58607aa，校验了目标工作流、分支、提交和 APK 的 SHA-256。
- audit/coretest/packaged_jvm.sh 仅在主机运行。它从已签名 APK 提取 JAR，按固定清单和包内校验和分别核对，在主机 JDK 21 上限制为内嵌 JRE 21 的模块。jdeps 发现 GameDumpGenerator 引用了该 JRE 不具备的 jdk.attach，桌面进程挂接不可用。JavaFX 和 JNA 的 JAR 内还藏有桌面及跨平台原生资源。它们不在 Android JNI 目录或游戏运行库的 ELF 统计中，不能按 Android 已验证组件计算。Android 渲染走 FCL 桥接，未调用桌面 JavaFX 图形栈。

### 交付包 1.3.9.25-core.4（1433）

|ABI|APK SHA-256|PT_LOAD 满足 4 KiB|PT_LOAD 满足 16 KiB（上次 → 本次）|
|---|---|---|---|
|arm64-v8a|b432fcce65ad0040eecc7c55fc67b86ce57e7eed4e8ac13f77c3df20953a4dd7|196/196|51/194 → 68/196|
|x86_64|5ba1f88e979d7328dfa2618f870b77aab31d666e59a46070e5fc529c572d6566|193/193|12/193 → 27/193|

两份包的 apksigner、zipalign -c -P 16 4、内嵌 Mesa 和 35 个 JVM 文件核对均通过。独立重跑 ELF 审计与 CI 原表逐字节相同。Maven AAR 与最终 APK 中的 ByteHook 和 ARM ShadowHook 库一致。packaged-jvm.log 记录了两个 APK 在主机上对原版和 Fabric 的入口正、反例测试。

两种架构各有 15 个既有原生库从未对齐变为对齐。libfcl.so 和 libpojavexec.so 在包内通过 DT_NEEDED 引用的依赖也已对齐。内嵌 JRE 21 的 32 个库均未达标，两个 LWJGL 版本、NG-GL4ES 和 Zalith libOSMesa_8.so 也仍需处理。每个 ABI 的 segments-16k.csv 和 alignment-delta.csv 显示分组与变化，bundled-closure-16k.txt 为静态分析，不包含系统驱动和动态加载。仍需替换或重新编译未达标库，再用 16 KiB 系统运行。用户先前报告设备为 4 KiB，这项发现不能用来解释该设备的退出。

## core.4 游戏结果

以下均为 GitHub x86_64 模拟器，Minecraft Java 1.21.1，独立实例，预置经过校验的游戏资源，官方限时模式。4 KiB 组为 API 37，模拟器 GPU 为 SwiftShader。默认走 Krypton Wrapper，另测内嵌 Zalith Mesa Softpipe。后者使用兼容分辨率、4 区块视距和 5 区块模拟距离。不同实例的出生点、朝向、捕获时刻也可能不同，不能只凭这组对比确定故障根因。

### [首次七组测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53112881544)

|组合|加入世界 → 保存全部维度的日志时间（UTC）|截图和判定|
|---|---|---|
|原版|08:41:05 → 08:42:31|近处草、土方块、树冠和天空可见。模拟器启动与保存有证据|
|Fabric 0.16.14，无额外 Mod|08:40:27 → 08:41:53|草坡、树木和天空可见。模拟器启动与保存有证据|
|Fabric 加 Sodium 0.6.13|08:41:22 → 08:42:49|可见近处林地及动物，画面左边有空白，远处地形未确认完整|
|Sodium 加 Iris 1.8.8 和 Miniature 2.19|08:41:31 → 08:43:02|已启用光影并创建主世界管线。三帧只见天空和 HUD。两处地平线下区域三次边缘比例均为 0，CI 与人工检查均判定失败|
|同一光影组合，Softpipe|08:41:18 → 08:43:05|首帧只见树叶和手，后两帧树木与草地可见，左侧大块空白。编译日志含 fogMix 未初始化和云层 uniform 警告。自动筛查通过，人工未验收|
|Sodium 无 Iris，Softpipe|08:41:51 → 无完成记录|加入世界后画面仍在加载，脚本提前点击，后两帧被提示框挡住。晚些时候可见树冠，保存未确认，首次测试无效|
|16 KiB 原版，API 35|未开始|系统启动后 input keyevent 82 返回 Broken pipe，APK 还没开始安装|

这两组 Iris 测试的主世界管线都建立过，没有看到致命着色器编译或链接错误。仅靠日志字段 graphics_failure=false 不能判定画面正确。空气、雾、地平线与真正缺失的区块还需在同一存档、同一视角下复测。游戏按钮样式初次读取告警保留在过滤日志中，未据此认定触屏正常。未证明同一存档重新打开、长时间运行、全部水体与阴影表现、真实手机 GPU 或 ARM64 世界内效果，没有提升兼容等级。

### 16 KiB 环境复测

- [API 35 单独复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53114351941) 两次均确认 getconf PAGE_SIZE 为 16384。第一次进入启动器后 system_server（PID 559）发生 SIGSEGV，第二次系统 activity 服务 Broken pipe。不能归因为游戏崩溃。
- [API 37 与 4 KiB 同 API 对照](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53115197018) 在 google_apis_ps16k 镜像安装并绘制首页后，Android App Compatibility 弹窗明确列出多个 LOAD segment not aligned，测试无法进入下一步。见 core4-vanilla-16k-api37-dialog/last.png。界面还对一些文件显示 Unknown error，未推断其原因为段未对齐。

### [Softpipe 复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53115024316)

5221c3b 仅修改测试端。原有脚本在服务器报告加入后等待 10 秒即尝试点击继续，这时渲染线程仍可能在准备世界。改为在指定分辨率的独立模拟器上识别官方限时模式初始提示框并等它消失，再间隔 32 秒取三帧。APK、光影包和编译检查不变。首次结果保留在带 -first 后缀的目录。

|组合|主世界与保存证据|人工复核|
|---|---|---|
|Sodium 0.6.13 + Softpipe|08:53:07 加入，08:55:59 保存全部维度|三帧有白桦林、草地与天空，视角有变化。没有启用 Iris|
|Sodium 0.6.13 + Iris 1.8.8 + Miniature 2.19 + Softpipe|08:52:36 加入，08:55:43 保存全部维度。已确认光影包和主世界渲染管线|三帧见近处林地，后两帧远处新增树和草。仍有 fogMix 警告，无法确认全部远景区块、水面与阴影。未认定完全兼容|

两组日志均报告 OpenGL 3.3 Compatibility Profile、Mesa 23.0.4 git-37c5c769a7、softpipe。软渲染依赖 CPU。未确认手机 GPU 性能、热量或帧率。测试包中此模式仅供 1.21.1 手动选择。保留两份默认渲染和实验渲染的原始结果，尤其是默认 Iris 的失败记录。

### [API 37 兼容模式观察](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/53115936397/job/164480119650)

705ff6b 仅在一次性模拟器上确认系统警告，未修改系统策略。实际页大小 16384。自动操作进入 CheemsGameWindow，日志显示找到了 JLI 并进入 Calling JLI_Launch。游戏窗口上再次出现系统兼容警告。超时前没有上游 HMCLCore 的完成标记、引擎就绪或加入世界记录。低内存回收的是 PID 3788 启动器进程，游戏进程 PID 为 5133。android_update_LD_LIBRARY_PATH 符号告警在成功的 4 KiB 组也出现，未将它认定为根因。两个目录中的 jli.log 可对照。16 KiB 原生兼容验收失败，兼容模式也没有进入世界的证据。

## 交付和回退

- APK 对应 3b5630ad12ffb40632f49195ad721c5251a2a857。后续提交仅用于测试与报告。构建依赖、固定上游提交、许可证和装配步骤见 .github/workflows/core-lab.yml、integration 与 docs/core-integration.md。源码归档为本仓库快照，外部上游源码与构建依赖按工作流获取。证据包内保留经筛选的日志、校验结果、截图和许可证。安装包不内置游戏、Mod 或光影包。
- 调试证书不保证与上一份实验包一致。正式版无需卸载，使用独立数据目录。停止使用测试版即可继续正式版。代码复查可从 95d0c5a 另开分支，上游核心集成节点为 1c935be，重建原生库节点为 3b5630a。
- 未具备正式发布条件。待办为替换不对齐的第三方库并重测，核对默认 Iris 地形渲染，补齐 Android 端上游服务，以及在真实 ARM64 设备上检查显卡驱动、账号授权、实际游玩、保存和重进世界。
