# Cheems Launcher · cheems.39.1

[GitHub APK](https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-39.1/Cheems-Launcher-cheems.39.1.apk) · [对应源码](https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-39.1) · [逐版清单](docs/cheems-39/releases.md) · [38.2 对照记录](TEST-REPORT-38.md)

**画面限制**　Android 37 模拟器测试中，26.1 至 26.1.2 的 Fabric + Iris 主菜单被黑块遮挡。1.21.6 至 1.21.11 有图形风险。26.2 至 26.4 仅可下载。测试光影包能输出指定色块，但地形显示不完整。建议先用 1.21.1 且不加光影。

## 安装入口

在「版本 → 游戏下载」选择一个版本，打开「安装组件 → 加载器」。选「Mod 加载器」可以挑平台和版本。只想装加载器时可跳过前置 Mod 和光影，安装后在「已安装」选择版本。

「光影加载器」按名称合并。尚未选择平台时，点 Iris 等名称，再选择兼容的 Mod 加载器和版本，确认要添加的光影加载器。换平台会切换实例。左侧「Mod」用于选前置组件，「光影」用于选光影包。已有世界可以在「版本 → 已安装」的存档管理中先复制再尝试其他实例。

- Iris 和 Oculus 针对不同的平台与版本。安装时根据对应的配置一并下载 Sodium、Embeddium 等所需依赖。两者一般不应装在同一个实例中。
- 在支持的 Forge 实例上，OptiFine 卡片会显示[官网](https://optifine.net/downloads)的文件名和标注的 Forge 测试版本。请先核对版本，从官网获取 JAR，再点「选择 JAR」添加到清单。版本不一致时有兼容风险。导入前需停用其他冲突的渲染组件。应用不分发 OptiFine。
- OptiFine 文件名和 JAR 结构检查仅用于识别目标文件，无法证明文件可信或兼容。此版本未实测 OptiFine 进入世界。

## 版本覆盖

- 104 个正式版中，69 个提供 Mod 加载器选项。新增 23 个旧版的实验性 Legacy Fabric 入口和 26.1、26.1.1、26.1.2 的 Fabric 入口。对旧版从 [Legacy Fabric](https://meta.legacyfabric.net/) 获取对应版本映射，26.1 系列使用 [Fabric](https://meta.fabricmc.net/) 无需 intermediary 的启动配置。保留 Android 专用窗口和输入适配。
- 33 个正式版有 80 组自动光影安装配置。新增 1.16.5、1.17、1.17.1、1.18、1.18.1、1.18.2 的 Fabric 和 Quilt 配置，以及 26.1 系列的 Fabric 配置。11 个正式版提供 OptiFine 手动导入。配置覆盖、下载成功、到达主菜单和世界内的渲染结果分开统计。
- 仍有 35 个正式版未接入 Mod 加载器。26.2 至 26.4 仍仅可下载。部分高版本存在图形风险。快照、Beta 和 Alpha 未新增加载器支持。

## cheems.39 自动检查

[界面回归 5a71562](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49675986532)使用测试数据逐条检查 933 个目录条目。核对了 148 组游戏与加载器组合的分类、版本选择、光影去重及切换原版，各条目均通过。该测试不启动游戏。对照正式版表格逐项核验了这 148 组结果。最初的界面审计脚本使用了不可用的 Flutter 匹配器，已改为检查匹配项数量。

运行 `python3 host/test/loader_profiles.py` 并提供从 Modrinth 获取的 JAR 目录，核对 156 份 Forge 系列安装配置、1342 个库路径、80 组自动光影配置以及 104 个不同 JAR 的大小、SHA-512 和 ZIP 完整性。另核对了 23 份 Legacy Fabric 映射文件的 SHA-1 和 9 份 26.1 系列的 Fabric 启动配置。

[首次打包 8086a7f](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49675370624)的 APK 审计仍引用旧版组件和光影数量，未发布。后续检查要求 APK 中三份组件和依赖清单与仓库文件逐字节一致，同时核对新增版本及清单数量。

[应用源码 ff216a2](https://github.com/Cheems-gta/Cheems-Launcher/tree/ff216a264060856fe94e871b88d3c1692ff12e60) 的 [Android 构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49676333653)通过，87 项 Flutter 测试和 Java 端目录、导入与冲突检查通过。[证书](docs/cheems-39/signed.txt)与 38.2 一致，保留构建产物的文件对齐。检查[实际 DEX 类](docs/cheems-39/inventory.txt)和[嵌套运行包](docs/cheems-39/signed-check.txt)未检出指定的旧 FCL 标记。继续使用 HMCL 参数处理和上游开源组件，见[声明](host/notices)。

版本号 1404。签名 APK 大小 308074971 字节，SHA-256 为 `3259fd42997f91bf5ec40a5620bcb0bab6835272e368d308f4a98e5e2d3b3bad`。

## Android 37 模拟器验证

[运行记录](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49676850659)使用 [afe1dcd 的测试脚本](https://github.com/Cheems-gta/Cheems-Launcher/tree/afe1dcda2ee5cb02dd51e3b40c9b77486b0d0cff) 和同一构建的 CI 签名包。设备架构为 x86_64。ARM64 手机上的黑屏、微软登录、联机、长时间游玩及十次连续冷启动未在本次验证。

### 首轮结果

20 组中 12 组通过。仅在全新测试实例进行自动安装。启动游戏前切换到飞行模式并使用本地档案。

- [1.21.1 光影加载器列表](docs/cheems-39/first/grouped.png)中只显示一个 Iris。[OptiFine 导入框](docs/cheems-39/first/publisher.png)经过打开和取消测试，之后未装 OptiFine 的 Forge 52.1.20 进入主菜单。
- 1.16.5、1.17.1、1.18、1.18.1、1.18.2 的 Fabric + Iris 到达主菜单。1.21.1 Fabric + Iris 选装 BSL 并启动，1.20.1 Forge + Oculus 未附加光影包也成功启动。
- 未添加 Mod 的 1.21.1 [NeoForge](docs/cheems-39/first/pickneoforge.png) 和 [Quilt](docs/cheems-39/first/pickquilt.png) 均创建世界并保存。
- 使用自制测试包进入世界，核对最终渲染结果中两处预设色块的 RGB 值为 (255, 0, 255) 和 (0, 255, 255)，随后保存。[1.21.1 Fabric + Iris](docs/cheems-39/first/pickrender.png) 和 [1.20.1 Forge + Oculus](docs/cheems-39/first/pickrenderforge.png) 均通过。测试色块用于验证光影生效，BSL 等光影包在具体机型上的画质仍待验证。
- 1.7 系列本轮未测。Legacy Fabric 在 1.8.9、1.12.2、1.13.2 下载映射时遇到重定向。1.17 Fabric + Iris 及 26.1、26.1.1、26.1.2 Fabric + Iris 启动时退出，26.1.2 仅装 Fabric 也退出。未将 1404 放入应用更新清单。

## cheems.39.1 修订

[诊断复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49678399623)在一次性模拟器上采集了三份启动异常。修订 [1d9c7c2](https://github.com/Cheems-gta/Cheems-Launcher/commit/1d9c7c2) 的 Java 检查通过，Flutter 测试仍要求 1.17 另装第三个 JAR，首次构建中止。随后在 [94e48ba](https://github.com/Cheems-gta/Cheems-Launcher/commit/94e48ba) 逐项校验两个 JAR 的文件名，并增加 GLFW 回调测试。

- Legacy Fabric 的 Maven 入口返回 HTTP 302。改为向最终 HTTPS 仓库请求映射，继续拒绝跳转并核对大小、SHA-256。重新下载并比对了 23 个可选旧版对应的文件。
- 1.17 的 Iris 1.1.1 内置 Sodium 0.3.0 的专用分支。第一次测试额外安装了 0.3.4，Iris 在初始化时报告不兼容。现在 Fabric 和 Quilt 的这个方案只下 Fabric API 和 Iris。如果从 39 升级且曾安装该组合，可在「设置 → 管理与卸载 Mod」中停用单独安装的 Sodium。保留用户文件。
- 26.1.2 使用 LWJGL 3.4.1。安装 Fabric 时，无论有无 Iris，均在注册 glfwSetPreeditCallback 时发生空指针异常。给 GLFW 3.4 的 Android 适配层补上回调存取、输入模式、光标矩形读写与提示处理。输入法仍由 Android 管理，GLFW 接收已提交的字符，不显示独立候选框。
- 在 Linux 使用打过补丁的 GLFW Null 平台运行 [IME 回归程序](audit/glfw/ime_test.c)，两次创建和销毁窗口，检查状态变化次数、回调替换、候选与光标矩形，均通过。中文触屏输入体验待手机验证。

### 构建与包检查

[签名包对应源码 94e48ba](https://github.com/Cheems-gta/Cheems-Launcher/tree/94e48ba8fe8737d47aa0f1dff672aa799be72297) 的 [构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49679830339)通过 87 项 Flutter 测试和 Java 检查。再次核验 80 组光影配置、104 个完整 JAR 及其中嵌入的 Sodium，未发现清单重复添加已内置的 Sodium。四份 Android 原生运行包均导出了 7 个待检输入法接口。[签名](docs/cheems-39/391/signed.txt)与 38.2 一致。检查[DEX 类](docs/cheems-39/391/inventory.txt)和[运行包](docs/cheems-39/391/signed-check.txt)未命中已知 FCL 标记，保留 HMCL 及上游许可。静态检查范围限于指定的标记和包结构。

版本号 1405。APK 大小 308083163 字节，SHA-256 为 `2d9de6626815fe51404d19e7417f445dcab4a3c3a9d9904fc70e365c34b95234`。
