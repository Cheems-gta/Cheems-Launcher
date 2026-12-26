# 第三方整合 · Android 39.23 验证分支

2026-12-26 核对开发中心、操作指南 0.0.6、Launcher 与 Making 项目档案及远端 40 个分支。main 为 cb7c2f6 的早期工程。选用发布构建 d37dddb 及同代码核查节点 e4edcb1，更新服务 783d30c 单独维护。不要以 main 覆盖现有包。原工作簿有 210 条分类、105 个版本、17 类加载器、461 条目标及 99 条额外调查。见 ../loader_matrix。运行时不读取 Excel。

## 来源与迁移边界

repos.json 是 GitHub releases/latest 及源码 HEAD 的独立快照。标签不等于本机所用版本，未打稳定标签的保留空值。license 是 GitHub 检测结果，不能替代附加条款、依赖及二进制授权核对。

|阶段|现状和参考|决策、风险及回退|
|---|---|---|
|2 核心|host/hmcl 仅含 HMCL ae3098e 的五个参数类和附加许可。Dart 仍管下载、身份及实例，Android 负责交接。HMCLCore 的游戏、安装、认证均需单独移植。Prism 的 .gitmodules 有 libnbtplusplus、vcpkg，桌面 Qt 路径不引入。|保留参数适配与现有账号存储。先对照清单和启动计划，再切单个安装器。旧实例只读复核。勿复制桌面 JavaFX 或 Qt 启动器。|
|2 运行|Amethyst 9423d60 提供选定图形、OpenAL、LWJGL 和 SDL 组件，Pojav b12ad04 提供 GL4ES 1.1.4。AngelAura Android OpenJDK 21/25 双 ABI 已有 SHA 校验与分阶段解压。|沿用一套 JVM、Surface、GLFW。8/17 和远端运行包更新未接入，不能假定用 21 可运行全部旧 Mod。NG-GL4ES 不替换现有库直到真机对照通过。保留兼容图形开关，Zink 失败回退原路径。|
|3 输入|FCL 和 Zalith 2 的 gradle/libs.versions.toml 均引用第五光的 Android proxy 0.0.5，Amethyst 有 TouchControllerUtils。上游 Maven Central 已有 0.0.9。游戏侧是独立 Mod。|复用官方客户端和布局，按实际握手选一套输入。保留原布局和无 Mod 游戏入口。Modrinth 将 0.3.2 标 alpha，不静默安装。触控编辑器及跨格式导入需单独验证。|
|4 组件|保留 Flutter 和原背景。|只变动安装选择与清单，撤回 UI 提交不改实例。|
|5 加载器|沿用逐版本证据与精确映射。|来源消失时标待查。不得以 L0 填充选项。|
|6–7 优化和兼容|已有 ModLibrary、ModIdentityCheck、FabricImportCheck、GameCrashAnalysis。|按发行文件、依赖和设备检查。无证据不写实例，不强制安装 Connector 或替换已有组件。|
|8 网络|当前发布树无 Making 调用，Cheems-gta/Making 为独立仓库。HMCL 有 Terracotta 管理器，FCL 与 Zalith 2 使用 TerracottaAndroidAPI。|不覆写 Making，不引入第二个 VPN 服务。陶瓦 AGPL 与 EasyTier LGPL 需分别核对实现和再发布条件。房间与联机回归待验证。|
|9 基岩|PCL SE 为 Hydrogen-Peroxide/PCL-Symbio-Edition，其 LegacyLauncher 使用 GDK、UWP 和包注册。BedrockBoot 与 BedrockLauncher.Core 的桌面安装流程不能作为 Android 授权或运行时。|不装入 Java 包。仅评估由 Android 调用已有合法安装的独立应用，尚未接入。|
|10 发布|旧版 39.22 是对照组。|先验证分支 APK。按相反顺序逐个 git revert 并以更高构建号覆盖安装，保留同一签名和数据目录，禁止清数据回退。|

L0 候选，L1 发行证据，L2 实际安装，L3 安卓手机运行，L4 稳定性和兼容测试。模拟器不计 L3。
