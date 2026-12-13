# Cheems Launcher · cheems.26.2 测试记录

## 构建与操作

本次测试以 [cheems.24](https://github.com/Cheems-gta/Cheems-Launcher/tree/3c39a7942eedaa6c1bfb0694c96f5a0a578ea206) 的绿色山峰图标、草原首页及侧栏为参照，沿用 [cheems.25.1 独立运行层](https://github.com/Cheems-gta/Cheems-Launcher/blob/0e13d3894247d9359ab6c7f663402a16f2d9172b/TEST-REPORT.md)。采用新的测试包名 `win.cheems.launcher.autonomous.v26`，避免临时开发证书冲突。请保留原应用，旧版私有存档、登录缓存、按键设置不会自动迁移。后续开发包签名可能变化。

1. 首页「离线登录」创建或选择本地昵称，可直接进入启动器管理版本与模组。没有微软授权也可以重启恢复本地昵称。选中本地昵称不产生游戏授权。
2. 点「版本」切换「已安装」和「游戏下载」，也可从「下载中心」进入「游戏下载」。输入版本号，选择结果行，再点「下载游戏」。本地列表通过客户端和元数据文件快速识别版本，实际启动前另做完整校验。
3. 首页「本地 Mod」选择 Fabric 或 Quilt，首次联网点「准备并启用」，再导入兼容的 JAR。通过「管理 Mod」卸载。加载器选择按游戏版本保存。每个版本的原版、Fabric、Quilt 分开存档。启用不兼容模组可能导致游戏启动失败。
4. 完整单人游戏需要在本应用验证过 Java 版所有权。在线登录成功后选「离线登录」切换到正版离线，避免点击会清除缓存的「退出账号」。昵称沿用正版 UUID。未授权不会自动进入微软网页或官方试玩。官方试玩需另行选择。

## 交付版本 cheems.26.2

[6dd29e6](https://github.com/Cheems-gta/Cheems-Launcher/commit/6dd29e6e57979d7a6c490e846b64cb5e6f4f34b3) 将 1.21.1 置顶。1.21.6 至 1.21.11 继续提供下载和搜索，列在末尾，列表和下载详情都有兼容性警示。调整了 Java 17 版本运行提示。未修改 .26.1 的 Java、原生代码或认证路径。

[构建记录](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48999098813) · [测试脚本 3b8cb9d](https://github.com/Cheems-gta/Cheems-Launcher/tree/3b8cb9d0bdd55670b988df05813f11aac83f69fe/host) · [交付包模拟器回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48999400305)

[下载 APK 与对应源码](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48999098813/artifacts/16626719236) · [构建源代码](https://github.com/Cheems-gta/Cheems-Launcher/tree/6dd29e6e57979d7a6c490e846b64cb5e6f4f34b3)

- 版本 1.3.5.0-cheems.26.2，版本号 1381，Android 8 及以上，arm64-v8a 与 x86_64。已验证 APK 签名和校验和。此开发证书与中间构建 .26 和 .26.1 的证书不同，同包名无法直接覆盖安装。请先保留存档。
- APK SHA-256 为 `c20cb8e317ce65758fbf7978553aa575099696ab5f572e2988d06711c944c226`。58 项 Flutter 测试、6 组 Java 测试及 ICU 参数检查通过。已核对打包后的绿色山峰矢量图标。
- 交付包内两套运行压缩包各校验了 278 项。DEX 统计为 25 个 Cheems 独立类、6 个 HMCL 类。未发现 com/tungsten/fcl、com/mio/ 或旧 app_runtime。仍保留 FCL 按键布局 JSON 导入兼容和仓库中的历史对照文件。仍依赖 HMCL 参数子集、OpenJDK、GLFW、LWJGL、MobileGlues 等第三方组件，来源与许可见[说明](https://github.com/Cheems-gta/Cheems-Launcher/blob/6dd29e6e57979d7a6c490e846b64cb5e6f4f34b3/README.md)。

### 交付包验证结果

Android API 37 模拟器，x86_64，4 KiB 页，1280×720。13 项任务均先通过同一 APK 的 SHA-256 检查，再完成共 21 个场景。启动游戏均明确选择官方试玩。无微软登录的本地档案操作单独测试。除应用内下载场景外，测试预置了经同一安装器校验的游戏文件，并跳过游戏首次辅助功能向导。

| 场景 | 证据及范围 |
| --- | --- |
| 离线登录 | 飞行模式下新建本地昵称、重启恢复、系统文件选择器导入 Fabric API、管理列表显示该 JAR。全程无微软登录。 |
| 1.20.1 下载 | 从空目录用本地昵称在应用内下载并校验，随后断网手动选择试玩，进入主菜单并正常返回。 |
| 原版主菜单 | 1.19 至 1.19.4、1.20 至 1.20.6、1.21 至 1.21.5 共 18 个正式版有主菜单截图和正常退出记录。未逐版本创建世界。 |
| 1.21.1 原版 | 两次离线进入同一个试玩世界，执行触控移动、转向和暂停操作，日志两次确认保存并返回 Cheems。 |
| 1.21.1 Fabric | 联网准备 0.16.14，断网导入 Fabric API 0.116.5+1.21.1，游戏日志确认加载与 Indigo 注册。进入世界、保存返回、断网卸载成功。 |
| 1.21.1 Quilt | 联网准备 0.28.1，断网启动，日志确认加载器版本、进入世界并保存返回。未验证 Quilt 专用模组。 |

证据包中 `ci` 为构建及设备日志摘录，首行指向原始任务。`android` 按场景保存截图，1.20.1 和 1.21.1 原版分别对应 download 和 world。签名、图标、运行包、DEX 和内存对齐结果分别见 signature、mark、inspection、dex 和 elf 文本。argument-check 和 loader-check 为同一开发周期的配置校验记录。

### 未通过或待验证

- 1.21.6 至 1.21.11 在前一构建图形或连接检查失败，详见下文。交付构建保留警示，未重复计入通过范围。Forge、NeoForge、等价交换 ProjectE 未支持。其他版本的 Fabric 和 Quilt 仅核对依赖，不代表游戏可用。
- 未验证真实账号登录、多人、完整正版离线单人、ARM64 手机、连续游玩 30 分钟或连续 10 次启动。没有证据表明用户设备的原生退出状态 6 已解决。仍有 39 个 ARM64 ELF 库的最小段对齐值为 4096，16 KiB 页设备兼容性待解决。
- Java 17 游戏版本目前用 Java 21 兼容运行，Java 8、17、25 独立运行包尚未接入。部分虚拟按键可能覆盖游戏提示和状态栏，仍需真机核对输入、蓝色文字问题及切到后台再返回的行为。

## 提交与验证范围

| 提交 | 结果 |
| --- | --- |
| [cd8ffd6](https://github.com/Cheems-gta/Cheems-Launcher/commit/cd8ffd6) | 恢复图标、独立本地档案和多版本下载，接入两套加载器与按版本隔离的实例。[第一轮](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48995480120)测试将输入框和结果行都识别成版本号。 |
| [3c0db3f](https://github.com/Cheems-gta/Cheems-Launcher/commit/3c0db3f) | 限定检查搜索结果行。[第二轮](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48995663887)57 项 Flutter 通过，构建后固定资源文件名检查失败。撤销了等待该包的模拟器任务。 |
| [896b981](https://github.com/Cheems-gta/Cheems-Launcher/commit/896b98193d1cc6a8b0a7fae75f3b2e9bac3dad9d) | [候选构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48995890505)按实际图标资源检查三条矢量路径与颜色。 |
| [a1ca014](https://github.com/Cheems-gta/Cheems-Launcher/tree/a1ca014e066d5d091327c75c91ece5d557c639d0/host) | 独立 Android 37 x86_64 模拟器脚本。脚本不编入应用。 |

- `python3 audit/check-official-templates.py` 校验了 24 份 Mojang 正式版清单和 HMCL 参数展开。正式版覆盖 1.19 至 1.21.11。测试身份只检查在线、已授权离线和试玩参数。只有试玩参数包含 `--demo`。
- `python3 audit/check-loader-profiles.py` 比对 Fabric 0.16.14 和 Quilt 0.28.1 的 48 份上游配置，下载核对 64 个公共依赖及映射 JAR 的长度和 SHA-256。未将游戏客户端或模组打包。
- 联网加载器文件存放在私有 libraries，SHA-256 校验通过才进入 classpath。Android 再次检查版本、加载器、实例路径及会话。JNI 按原版、Fabric、Quilt 选择各自入口类，Quilt 采用配置指定的 JVM 参数。HMCL 保留参数规则子集，图形和 Java 等第三方库及许可见 README。
- [cheems.26 模拟器初测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48996228303)使用构建 896b981。官方试玩 1.19.2、1.20.1、1.21.4 能退出菜单，1.21.1 存取世界两次，Fabric API 导入、Indigo 注册、卸载通过，Quilt 进入世界并保存。未登录从空目录下载 1.20.1 成功，另测飞行模式建档、重启、导入。1.21.8 渲染时菜单缺失，1.21.11 的 ADB 连接中断，均未通过该轮检查。
- [e65a759](https://github.com/Cheems-gta/Cheems-Launcher/commit/e65a759352ed60889a5f515884d19c317ddd53f8)将 1.21.5–1.21.11 的图形库和缓存与已有路径隔离。该组使用 MobileGlues 2.0.1，LWJGL 过滤持久缓冲和 DSA 扩展。来源、校验值及 LGPL 2.1 见 runtime/stage-graphics.sh、runtime/package-runtime.py 和 host/notices/MobileGlues-LICENSE。没有引入插件应用代码。其余版本保留原有图形库。

## 多版本回归基线 cheems.26.1

[构建与检查](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48997203910) · [APK 与对应源码](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48997203910/artifacts/16626099305) · [模拟器测试脚本](https://github.com/Cheems-gta/Cheems-Launcher/tree/3381a00420a720ba29172d7f511f47e7b48c34fd/host) · [模拟器回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48997548400)

- 版本 1.3.5.0-cheems.26.1，版本号 1380。Android 8 及以上，arm64-v8a 与 x86_64。开发证书签名，不可覆盖之前同包名的 .26 测试构建。
- APK SHA-256 为 `e8889fe819e01c309a99edbc0d8b12c40216b8dc7d77af4cf4fc9caf38015b2f`。下载复核一致。57 项 Flutter、6 组 Java 和 ICU 参数检查通过。AAPT 解析的应用图标位于 res/iF.xml，三条路径和填色与 .24 的山峰图标一致。
- 两套运行包各检查了 278 项。已核实两个 ABI 内的新版渲染库与上游发布文件对应的库字节一致，JNI 桥接含 Quilt 客户端入口，APK 含 MobileGlues 许可。DEX 中 Cheems 独立类 25 个，HMCL 参数及规则类 6 个。com/tungsten/fcl、com/mio/、旧 app_runtime 分别从 .24 的 4922、599、72 降至 0。未检出已知 FCL 运行标记，此检查不等于第三方代码来源证明。仓库仍保留旧版对照文件以及虚拟按键布局的 JSON 格式兼容。
- 测试平台为 Android API 37、x86_64、4 KiB 页、1280×720。除从空目录下载的独立测试以外，使用同一安装器预置经校验的 Mojang 依赖和游戏文件，并在临时模拟器跳过初始辅助功能向导。创建本地用户和管理模组不要求微软登录。游戏进程验证均主动选择官方试玩，不覆盖正版存档或登录流程。

### 逐版本核对

第一轮 11 个双版本任务在启动第二个版本时重复创建已有的试玩昵称，脚本没有进入预定版本，不算第二个版本通过。另有 1.20.4 进程检查未通过。已用[独立模拟器复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48998233099)，对应脚本 [ac26348](https://github.com/Cheems-gta/Cheems-Launcher/tree/ac26348ecf79d865c80ea875f18310b79887adc5/host)。各组结论只取各版本自己的进程、当轮游戏日志、主菜单截图及正常退出记录，不以整个任务状态代替单个版本的结果。

| 原版版本 | cheems.26.1 的模拟器结果 |
| --- | --- |
| 1.19、1.19.1、1.19.2、1.19.3、1.19.4 | 5 个版本均进入试玩主菜单并正常退出。 |
| 1.20、1.20.1、1.20.2、1.20.3、1.20.4、1.20.5、1.20.6 | 7 个版本均进入试玩主菜单并正常退出。1.20.1 另在新安装中经本地档案登录、应用内下载、断网手动选试玩后进入主菜单。 |
| 1.21、1.21.1、1.21.2、1.21.3、1.21.4、1.21.5 | 6 个版本均进入试玩主菜单并正常退出。1.21.1 断网进入同一试玩世界两次，两次均保存并退出。 |
| 1.21.6、1.21.7、1.21.8、1.21.9、1.21.10 | SwiftShader 间接渲染模式下画面异常，未通过菜单交互和退出检查。 |
| 1.21.11 | SwiftShader 间接渲染模式下模拟器 ADB 连接超时，无法确认完成启动。 |

1.21.1 Fabric API 0.116.5+1.21.1 断网从系统文件选择器导入、校验原文件、识别 Indigo、进世界、保存及卸载通过。Quilt Loader 0.28.1 由游戏日志确认，进入世界并保存。没有验证 Quilt 专用模组。没有把原版启动测试视为全部加载器和模组组合通过。

[第二种模拟器图形后端试验](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48998895778)使用同一个 .26.1 APK 与 swangle。模拟器在取得游戏画面之前失去连接，未取得可用的游戏证据，无法据此判断另一种驱动是否可解决问题。
