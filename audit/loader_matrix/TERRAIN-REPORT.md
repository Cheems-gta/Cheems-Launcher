# Cheems 光影地形回归记录

分支 `cheems-loaders-39-25`，起点 `8150829`。本次没有增加加载器、改动更新源或发布正式版。下载包属于独立的 `win.cheems.launcher.lab`。这些 Lab 构建使用不同的 Android 调试证书，不能相互覆盖。若已有同包名测试版且证书不符，请保留原安装和存档，另用空白测试设备。

## 最新交付 · Lab 123

[渲染回归、失败项与实机限制](LAB123.md) · [保留 560 条原始记录的对照表](compatibility-lab123.xlsx)

## 历史交付 · Lab 120

[APK 对应源码 79fc701](https://github.com/Cheems-gta/Cheems-Launcher/commit/79fc701) · [构建与七组回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52501358520) · [同档开关光影对照 3cde1ba](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52503009185)

1.18.2 的 Iris 和 Oculus 在本轮 x86_64 模拟器上各自达到测试光影 L4。1.21.1 Iris 仍然缺失地形，1.16.5 两组未通过。仅交付独立测试 APK，未发布正式更新。**ARM64 手机未实测**。不要卸载已有应用或清空原存档来安装测试包。

|Lab 120 用例|Mod 加载器|光影引擎|画面、限制与原始证据编号|
|---|---|---|---|
|1.18.2 新实例|Fabric 0.16.14 L3|Iris 1.6.11 L4|可见草地、牛和白桦林，转向及保存退出通过。162428965790|
|1.18.2 新实例|Forge 40.3.11 L3|Oculus 1.6.4 L4|树冠、树干和远景清晰，转向及保存退出通过。162428965890|
|1.21.1 新建原版世界|无|无|草地、树木、快捷栏切换、背包和保存退出通过。162428965963|
|1.21.1 Iris 新世界与回放|Fabric 0.16.14 L3|Iris 1.8.8 L3|两次均可见标记和实体，但无地形。162428965852、162429583412|
|1.21.1 关闭测试光影包|Fabric 0.16.14 L3|本次只记安装 L2|地形未恢复。162429583462|
|1.17.1 纯加载器|Forge 37.1.1 L3|无|主菜单可见版本及 Mods 按钮，正常退出。162428965857|
|1.16.5 Iris|Fabric 0.16.14 L2|Iris 1.4.5 L2|Render thread SIGSEGV。三次复现的 GL4ES 前七个栈帧偏移一致，第六号帧在 glShaderSource+0x267。162428965793|
|1.16.5 Oculus|Forge 36.2.41 L3|Oculus 1.4.8 L3|编译 centerDepthSmooth.fsh 仍报 texture2D 重载不匹配，随后 SIGSEGV。162428965762|

**1.18.2 如何触发**　Lab 在进入 JVM 前检测已启用的特定 JAR 文件名和实例目录，限下文两套组合、MG201 路径、GLES 顶点 uniform 上限不超过 256 的新实例。只创建对应混入配置，不替换同名文件。检测到存档目录、既有游戏日志、Sodium 或 Rubidium 选项时跳过。两组日志均确认 `fresh instance mixin config=1`、`vectors=256 region adapter=0`。进世界和转向后，测试光影的双色标记均可见，两个进入世界画面的采样均为 96/96。关闭旧版区块混入可能降低性能，未做帧率或长时稳定性验收。复测时只在全新 Lab 实例使用 CheemsTest.zip，绿色和色标为预期效果。无需手工写混入文件。

**1.21.1 绘制定位**　限定 SwiftShader GLES 3.0 和已匹配的实验组合，将索引基址转换为顶点属性偏移并在绘制后复位。独立 Linux Mesa 测试 `71d233a` 与原生绘制结果整帧一致。Android 模拟器实际记录 `rebased=1`，但新世界和两个同档用例全部被画面检查拦下。该实验保留在 Lab 120 供复现，不作为已解决方案，未启用到 ARM64 手机 GPU 或正式版本。下一步应在区块顶点上传和解码处对照 GPU 上的实际缓冲数据、坐标范围与变换结果，仅替换基址处理不足以恢复地形。

**证据**　Lab 120 共九次 Android 任务，其中四次通过，五次失败。累计 35 次任务，205 张原图，10 次设备同档校验，保留两次环境中断。全表累计最高为 L1 270 项、L2 10 项、L3 22 项、L4 2 项，另有 256 项未分级。L4 两项都是 1.18.2 光影组合。按唯一版本与组件计数，不重复累计 Lab 118 和 Lab 120。

**构建**　APK 包名 `win.cheems.launcher.lab`，版本 `1.3.9.25-lab.120`，SHA-256 为 `9f8945b5cfc16434b3f539f3c0198d419a0703c1b808f74468484f31d900437b`。调试签名 v2 验证通过。四份嵌套运行包均无 NG-GL4ES。维护 39.25 的八个更新基线文件不变，未改登录、触控和正式 UI。35 项本地检查及 CI 的路由、Forge 下载、Flutter 全套 136 项测试通过。未将这些结果计入世界内等级。

## 怎么读结果

- L1 识别，L2 下载安装，L3 启动至主菜单，L4 进入世界并确认具体 Mod 或光影效果。成绩限定于表内组合与环境。已经下载但本次刻意关掉的光影包不算实际运行。
- 光影 L4 要求日志确认加载测试包并加入世界，画面有可见地形，转动视角后仍能显示，测试标记存在，最后保存并正常回到 Cheems。Fabric 和 Forge 单独记分。没有独立验证普通 Mod 的生效情况，未将加载器随光影升到 L4。
- 测试包 CheemsTest.zip 取自主机测试夹具 `6540b34`。它给画面加绿色调并在最后一个渲染阶段输出紫红和青色标记。1280×720 原图在 (304,360) 与 (336,360) 采样。这个测试不覆盖真实重型光影的阴影贴图、反射或性能。
- `e2f6491` 在后续 CI 中增加画面检查。对比进入与转向后的原始图片，要求图像不同、固定采样区域 96 个小格至少 12 个具有纹理，并对启用光影的测试要求双色标记。阈值只用于阻止明显空白画面误报，不能自动判 L4。平坦地形或异常界面仍需人工看图。CI 旧任务的绿色状态只表示当时的脚本跑完。
- 测试在 GitHub Actions 独立 Android API 37 x86_64 模拟器上进行，内存 6144 MiB，普通对照为 Google SwiftShader GLES 3.0。启动前开启飞行模式，通过启动器的本地档案 Builder 进游戏。客户端资产事先按测试夹具准备，不代表手机公网全量下载。ARM64 真机、微软登录、长时稳定性及常用光影包均未验收。

## 1.21.1 同档对照

在 [Lab 118 原版](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52456070562/job/162273572243) 创建并保存世界。每个对照实例独立复制，启动前核对解包后与设备内的 level.dat，SHA-256 均为 `f892f0d7ae02ca1a4bc313b412452f26392e2b20bfd7ef2f24f575326883efe2`。存档只作临时 CI 夹具，不包含在交付包中。

[六组对照](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52456828452) 使用 1.21.1 原版、纯 Fabric 0.16.14 和 Iris 1.8.8 搭配 Sodium 0.6.13。原版与纯 Fabric 在同一出生点能看到叶片、水面和白桦林。Lab 117 与 Lab 118 的 Iris 测试均显示实体和方块轮廓，转向或等待后仍看不到地形。关闭光影包后，滤色和标记消失，地形没有恢复。写入关闭高级暂存缓冲的配置也未恢复地形。

`008985a` 对指定文件组合隔离 MobileGlues 2.0.1.1 配置及函数入口。Zink 的 EGL 上下文创建失败，错误 0x3009，回退至 MG201。模拟器日志中 multidrawOrderElementsBaseVertex 最终为 unroll。该路径未修复地形，不把配置意图当成驱动实际支持的能力。没有把旧版混入开关套用到 0.6.13。

在[仅启用 Sodium 的同档实例](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52458516176/job/162281572084)中，核对两份下载后只在临时实例中停用 Iris，检查进程日志和 JAR 列表。和纯 Fabric 一样使用 MG，转向、俯视后依然透明。该模拟器无需 Iris 即可复现问题。尚不能归因于某个特定 GL 函数或断言物理手机也会复现。

[额外剔除对照](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52458337451/job/162280982575) 实际读取 use_block_face_culling 与 use_fog_occlusion 均为 false，仍未恢复地形。ANGLE + SwiftShader Vulkan 的两次尝试在启动器 Activity 启动时 ADB 均掉线，未进入游戏，无画面，作为环境中断记录。Lab 119 新建的原版世界正常显示泥土与石壁，快捷栏 5、9、1 和背包切换、保存退出通过。Lab 119 新建的 Iris 世界仍缺地形。

下一步应优先比对 Sodium 向驱动提交的区块顶点属性、索引及带基顶点的批量绘制，核查实际驱动的整数属性和索引处理。不要继续盲改光影包或依赖。ARM64 复测要记录 SoC、GPU、驱动、实际后端，在同一份新测试存档中依次跑纯 Fabric、只启用 Sodium、启用 Iris 测试包，并保留进世界与转向后的原图。

## 1.18.2 区块链接错误

[初测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52456070562) 的两条路径都报 `Vertex shader active uniforms exceed GL_MAX_VERTEX_UNIFORM_VECTORS (256)`。原区块着色器为 256 个偏移保留空间，还要使用矩阵等其他 uniform。

[Lab 118 旧开关对照](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52456219591) 在空白测试实例中写入 `mixin.features.chunk_rendering=false`。以下两组均出现真实地形、双色标记，转动后可见，保存退出通过。这个阶段没有默认写入用户实例。

|测试组|实例内的测试配置|证据目录|
|---|---|---|
|Fabric 0.16.14 + Iris 1.6.11 + Sodium 0.4.1 build 15|config/sodium-mixins.properties|frames/162274069256|
|Forge 40.3.11 + Oculus 1.6.4 + Rubidium 0.5.6|config/rubidium-mixins.properties|frames/162274069163|

`d2391af` 在 Lab 119 尝试保留区块渲染。仅当实际 GLES 顶点 uniform 上限不超过 256，且原始代码符合已核对的 1.18.2 布局时，改用首项偏移加按区块索引计算的坐标。按 x×32 + y×8 + z 复核了全部 256 个索引。Linux llvmpipe GLES 3.2 上两组顶点着色器的适配前后版本均可编译。这项测试不验证 Android 实际链接和图像。

Lab 119 两组日志均确认实际限制为 256 且进入压缩分支。Iris 的链接错误不再出现，但进入游戏后只显示实体和色标。Oculus 在 Rubidium 的 GlProgram.bindUniformBlock 抛出 `No uniform block exists with name: ubo_DrawParameters`，joined-1.png 已回到启动器报错页。两组均未通过。提交 `3204576` 已将该方案从默认路径移出，仅保留显式诊断，原本可用的 Lab 118 开关配置仍单独保留。

## 1.16.5 渲染线程

Lab 118 的 Fabric 0.16.14 + Iris 1.4.5 + Sodium 0.2.0 build 4 在 GL4ES Render thread 出现 SIGSEGV。Forge 36.2.41 + Oculus 1.4.8 + Rubidium 0.2.13 的 centerDepthSmooth.fsh 报 texture2D 重载不匹配，随后也出现 SIGSEGV。关闭旧版区块混入后两组仍未通过。编译报错和崩溃的因果关系未证实。Lab 119 为这两组在测试包中引入 NG-GL4ES、GLES 3 上下文，保留错误日志。

Lab 119 的 NG-GL4ES 更早失败。Iris 报 GLFW 65544，提示无法获取入口。Forge 在 ClientVisualization.initWindow 处失败，两者均未进入主菜单。日志中的 LWJGL Java 与原生库版本警告仍需单独核查。提交 `5350ff5` 已取消后续 Lab 默认打包 NG-GL4ES，需显式开启诊断构建才会带入，并拒绝暂存目录中的遗留库。回退后本地 34 项检查及 [CI 复核](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52459487917) 通过，该次提交未打包。已构建的 Lab 119 仍包含本次失败的试验，不能当作 1.16.5 修复版。

## 代码、许可与复核方式

|节点|改动或复核范围|
|---|---|
|[008985a](https://github.com/Cheems-gta/Cheems-Launcher/commit/008985a)|Lab 118 图形入口、版本匹配、单独配置目录和回退路径|
|2fe217a、5db6695、8092a9a|失败日志、旧版混入开关、一次性存档与六组同档回放|
|[d2391af](https://github.com/Cheems-gta/Cheems-Launcher/commit/d2391af)|[Lab 119 构建及七组回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52457305550)，NG-GL4ES 与 1.18.2 顶点 uniform 处理|
|2ee83b6、984dc15、1c01472|ANGLE、雾与方块面剔除、只保留 Sodium 三类补充对照和环境重试|
|e2f6491、0ba5db2|将地形检查加入后续任务，限制实验路由仅在 Lab 启用。Lab 预处理结果与 d2391af 一致。此处指 Lab 119 构建。|

按节点回退时，先停用相应测试组合。普通构建默认不启用这些试验。回退单个改动用相应提交的反向补丁，若存在依赖应从最新依赖项开始。没有覆盖正式安装、已安装 Mod 或用户配置。

- 参考 [FCL 的区块渲染选项](https://github.com/FCL-Team/FoldCraftLauncher/blob/07e0ebffcbf06a9c59e70a775ef411c75b5f8ecd/FCL/src/main/java/com/tungsten/fcl/game/FCLGameLauncher.java#L282) 及 [Zalith Launcher 2 的独立渲染后端](https://github.com/ZalithLauncher/ZalithLauncher2/tree/38c3e644389bd7f6659ec62c0234910e9d63f768/ZalithLauncher/src/main/java/com/movtery/zalithlauncher/game/renderer/renderers)。上游按渲染器应用选项，Cheems 的 MG201 + 旧开关是独立实验。未移植启动器 Java/Kotlin 类，也未隐藏编译错误。
- 复用已有 [MobileGlues 2.0.1.1](https://github.com/MobileGL-Dev/MobileGlues-release/releases/tag/V2.0.1.1) 和 [对应源码](https://github.com/MobileGL-Dev/MobileGlues/tree/99c5dbf69077621124bcd8ba97204aa295f7c955)，LGPL 2.1。Mesa/Zink 和原 GL4ES 仍走既有发行来源。源码及许可路径见 runtime/package-runtime.py。
- Lab 119 从 [FCL 固定 AAR](https://github.com/FCL-Team/FoldCraftLauncher/blob/07e0ebffcbf06a9c59e70a775ef411c75b5f8ecd/FCL/libs/NG-GL4ES-release.aar) 按 ABI 只提取 libng_gl4es.so。AAR SHA-256 为 `b2ce8c0e3a45ce89370a49b8b071e151e319152d84b1c68ca2ac4258360cbf7b`。复用的是第三方库，[NG-GL4ES 的 MIT 声明](https://github.com/FCL-Team/NG-GL4ES/blob/472f55e549e2bc76c87454905db52661c3cf57a9/LICENSE) 随嵌套运行包保留。未声称 AAR 由该许可证提交可重复构建。
- 运行 `python -B audit/loader_matrix/report_render.py` 可从前一版工作簿及 render-results.json 重新生成兼容表。保持 560 个唯一组合、105 个游戏版本、17 种加载器。旧结果与本次结果、累计最高等级分别记录。累计最高不代表所有构建或所有设备都达到该等级。
- 证据包解压后安装 Pillow，在解压目录运行 `python render_evidence.py .`。逐一核对原始 PNG 摘要、色标、纹理统计、对应任务与包摘要以及同档校验。每项任务的日志摘录见 logs，完整 CI 地址在日志首行。frames 以任务编号分组。因启动中断没有截图的任务保留其原始报错。
- 旧版测试包和配置仅用于空白测试实例复现。Lab 118 APK SHA-256 为 `5b177a01a3b3eca71e33d781bbc7d54fba0f0456d092d000ae2cf88b043cef14`。Lab 119 APK SHA-256 为 `2b1bca7701ce1686d2a543091beca01a3b7951916a9c236a66709784978e571c`。Lab 119 通过 apksigner v2 校验，已核对两个 ABI 的原生库摘要和许可证，详见 inspection.txt。
