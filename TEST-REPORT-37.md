# Cheems Launcher · cheems.37.1 安卓测试记录

[直接下载 APK](https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-37.1/Cheems-Launcher-cheems.37.1.apk) · [版本页与对应源码](https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-37.1) · [构建日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49511225935)

- 发布源码提交为 [d423989883b7cafc18d76ea82cfb77e1b8427fe6](https://github.com/Cheems-gta/Cheems-Launcher/tree/d423989883b7cafc18d76ea82cfb77e1b8427fe6)，分支为 `runtime-autonomy`。
- Android 包名为 `win.cheems.launcher.autonomous.stable`，versionCode 为 1400。游戏运行库覆盖 arm64-v8a 和 x86_64。仅有 Flutter 外壳支持的 32 位设备不支持启动游戏。APK 大小为 308066779 字节。
- 发布 APK 的 SHA-256 为 `d3a87a0d9bc6d6a1ff0ef239843d009c1f05a630250d733554879c94010def6a`。公开签名块见 [37.1.json](audit/signing/37.1.json)。发布证书与 CI 临时签名不同，使用 [签名工具](audit/signing/prepare.py) 比较并核对所有应用文件。
- 旧试验包的应用标识或签名不同，不能从旧包直接覆盖安装。请先保留旧启动器和世界。新包中的跨版本存档库在当前应用内工作，不能读取另一个 Android 应用的私有目录。

## 手机操作

1. 在「版本 → 游戏下载」点搜索框左侧的分类，也可以直接输入完整版本号。默认分类是正式版。首次打开或仅浏览、下载时首页不显示游戏卡片。在「版本 → 已安装」点版本名称后才显示「开启你的世界」。支持加载器的版本可切换本地 Mod。重开时只恢复手动选择且仍在本机的版本，卸载选中的版本后首页留空。
2. 在「版本 → 已安装」找到目标版本，点文件夹图标，选择其他实例或归档中的世界，点「复制」。目标使用该版本当前选中的加载器。复制不会覆盖原世界，也不自动安装原世界所需的 Mod。请在副本上测试，尤其是降级、快照、愚人节版以及跨加载器使用时。
3. 点垃圾桶后确认卸载会清除这版的原版与各加载器实例，包含客户端、Mod、光影、资源包、截图和设置。存档目录在删除前移到应用内归档。共享的依赖、下载缓存和其他游戏版本保留。若发现链接目录或存档移动失败，停止删除。清除整个应用数据会同时删除归档。
4. 在「设置 → 检查更新」里检查后续版本。下载后校验长度、摘要、Android 包名、证书和更高的版本号，再交给系统安装器。取消后可复用已完整校验的安装包。首次安装仍需手动打开 APK。

## 分类及兼容范围

| 分类 | 官方清单 | 有启动配置 | 仅下载 |
| --- | ---: | ---: | ---: |
| 正式版 | 104 | 101 | 3 |
| 快照 | 474 | 439 | 35 |
| 愚人节 | 9 | 9 | 0 |
| 预发布及候选版本 | 285 | 264 | 21 |
| 远古 Beta | 26 | 26 | 0 |
| 远古 Alpha | 35 | 35 | 0 |
| 总计 | 933 | 874 | 59 |

启动配置表示已接入参数、资源和窗口路径。只有观察到标题画面或世界的版本才能记为对应的运行测试通过。本次仅覆盖 Mojang 官方索引中提供的版本，未收录已从上游撤下的版本。普通快照和特殊版暂不提供自动 Mod 加载器。

[分类菜单](docs/cheems-37/categories.png) · [Alpha](docs/cheems-37/alpha.png) · [Beta](docs/cheems-37/beta.png) · [Beta 下载结果](docs/cheems-37/beta-download.png) · [加载器](docs/cheems-37/loaders.png) · [前置 Mod](docs/cheems-37/mods.png) · [光影](docs/cheems-37/shaders.png)

## 分阶段证据

| 提交 | 构建或检查 | 结果与局限 |
| --- | --- | --- |
| 6040e1b、d22aa0c、5127851 | 恢复带图标的分类和首页空选择，按版本保存加载器修订号 | 后续构建覆盖，未单独发布 cheems.35 |
| ad922ef | [初始版本矩阵](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49291069444) | 104 个正式版安装页。早期 1.13 至 1.16.5 有白屏，Java 25 缺少运行库 |
| d1a607f | [修订构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49451622317) 和 [旧版回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49451673855) | 1.13 至 1.18.2 共 22 个版本观察到主菜单。26.1 系列预置数据校验失败，随后将准备工具与应用绑定到同一批清单 |
| 8ca36cf、72218e6 | [历史版构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49453707747) 和 [Android 37 样本](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49453808749) | 19 项中 12 项自动通过。检查到 1.8.9、1.12.2、15w14a、[20w14infinite](docs/cheems-37/infinite.png)、24w14a、24w14potato 的主菜单。早期 AWT 窗口启动失败，26.1.2 和 26w14a 退出，1.21.7 缺少菜单。分类自动输入脚本有一项未清空搜索框 |
| a3e669b、2d77893 | [933 个安装页测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49453957100) | 933 项通过，覆盖 122 组版本与加载器及 65 套光影方案。仅验证页面和选择逻辑。另核对 [61 个远古 JAR](docs/cheems-37/checks/clients.txt)、[58 个资源索引](docs/cheems-37/checks/assets.txt) 和 [874 套 HMCL 模板](docs/cheems-37/checks/templates.txt) |
| 7955dde、b6bf00b | [卸载与存档构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49455691991) 和 [窗口复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49455740218) | 79 项 Flutter 测试通过。首轮 Maven 429 后改用校验相同摘要的镜像。a1.2.6 进入[主菜单](docs/cheems-37/alpha-before-sizing.png)，当时未铺满屏幕。b1.7.3 和 1.0 仍会退出 |
| 4655b6a | [更新机制构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49506838159) 和 [设备检查](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49507113788) | 81 项 Flutter 测试通过，后续将更新缓存统一为 Android 私有目录 |
| a397c3d | [缓存路径和下载中断回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49507384178) 和 [Android 更新与游戏样本](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49507735568) | 81 项 Flutter 测试通过。此前在 b1.7.3 与 1.0 捕获到 JRE 的 libfontmanager.so 找不到同目录 libfreetype.so，移交修订版复测 |
| d423989 | [发布候选构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49511225935) 和 [历史版本与游戏复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49511827613) | 详情见下文 |

## 本次发布候选

测试设备为 Android API 37 x86_64 模拟器。构建 1398、1399 用于回归，1400 对应本次发布。游戏用例运行在同一构建产物的 CI 签名包上，发布包使用固定证书。检查脚本逐字节比对 APK 内的应用内容。

- 构建 1398 和 1399 均通过卸载和存档测试。用合成文件检查取消卸载、清理指定版本的所有实例、保留 1.21 的数据、归档 1.21.1 Fabric 世界、复制到 1.21 原版并排除旧 session.lock。该用例只验证文件管理，未用真实世界验证降级。[已安装页](docs/cheems-37/installed.png) · [确认范围](docs/cheems-37/confirmation.png) · [存档库](docs/cheems-37/library.png) · [复制结果](docs/cheems-37/copied.png)
- 构建 1399 的 1.21.1 原版用本地玩家创建世界、[进入游戏](docs/cheems-37/played-1399.png)并保存，日志确认所有维度写入且生成 level.dat。[Fabric 0.19.5](docs/cheems-37/fabric-1399.png) 也进入世界并保存。另一次在首页关闭本地 Mod，启动原版，再开启并[恢复原 Fabric 实例](docs/cheems-37/resume-1399.png)。a1.2.6、1.12.2、[24w14a](docs/cheems-37/snapshot-1399.png)、24w14potato 有主菜单截图。b1.7.3 未通过。
- 安卓包管理器拒绝了不同签名的更新。用相同测试证书对 1398 和 1399 签名后覆盖安装成功，应用 UID 及世界、Mod、光影和设置四类测试文件保留。此用例使用 adb。
- 首次构建 1400 时，字体库和 OpenGL 兼容库重复使用同一错误码导致 [Java 编译失败](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49508968171)。0a0d846 已区分两个错误码。[第二次构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49509906912)遇到 Maven Central 限流。22635fd 为 Gradle 添加 Google 的 Central 镜像，同时移除下载详情对首页的自动选择。该提交通过了 82 项 Flutter 测试，[Gradle 拒绝添加项目级仓库](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49510718554)。随后将镜像配置放在设置级，并沿用各项目的仓库策略。
- [签名校验](docs/cheems-37/checks/signed.txt) · [应用与嵌套运行包检查](docs/cheems-37/checks/signed-check.txt) · [早期 1.21.7 菜单异常](docs/cheems-37/broken-1.21.7.png)
- 构建 1400 通过 82 项 Flutter 测试，另通过启动参数、运行库、物品栏、Mod 管理、内存、崩溃分析和原生堆栈测试。最终包有 1050 个 DEX 类，其中 39 个为 Cheems 独立主机类，6 个来自 HMCL。Android 回归结果随测试完成补充。


## 依赖和许可

- Cheems 自有 Flutter 界面、Android Activity、Surface 和 GLFW 适配、游戏进程与 Binder 参数交接、触屏及虚拟按键、版本下载和校验、世界管理、更新与崩溃诊断。
- [HMCLCore](host/hmcl/README.md) 用于参数和规则解析，保留必要声明。第三方依赖仍包括 Flutter、AndroidX、OpenJDK 21 与 25、GLFW、LWJGL、LWJGLX、GL4ES、MobileGlues、Mesa、OpenAL 和 JNA。未内置 Minecraft 客户端或 Mod 文件。LaunchWrapper 和 ASM 随对应历史版本按官方清单下载。
- [检查脚本](host/verify-apk.py) 和 [DEX 清单](docs/cheems-37/checks/inventory.txt) 对发布包及嵌套运行包核查指定 FCL 标记，未发现已知 FCL 主机类、桥接通道或旧运行包。保留的历史对照代码未参与本次构建。扫描范围限于列出的包名、文件和标记，不能独立证明所有第三方源码来源。
- [项目许可](LICENSE) · [HMCL 声明](host/hmcl/LICENSE) · [第三方声明](host/notices) · [运行包与上游地址](runtime/package-runtime.py)

## 仍待验证

手机 ARM64 真机、此前反馈的 Android 37 堆指针 SIGABRT、真实微软账号登录、在线多人游戏、所有版本与 Mod 组合、真实世界的跨版本兼容性、连续启动 10 次和连续游玩 30 分钟均未完成验收。切换 Android 应用包名不会迁移私有数据。更新器的线上跨正式发布版本流程需有下一版同签名 APK 后复测。
