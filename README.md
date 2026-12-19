# Cheems Launcher · cheems.39.10 安卓测试版

[下载 cheems.39.10 APK](https://updates.cheems.win/android/Cheems-Launcher-cheems.39.10.apk) · [正式版兼容清单](docs/cheems-39/releases.md) · [测试记录](TEST-REPORT-39.md)

**应用内更新**　39.9 可在首页检查更新。若无法直连，请用相同签名的新版覆盖安装，勿卸载或清除数据。Gitee 分发仍待授权验证。

**Mod 导入检查**　同一实例的相同文件改名后再次导入会跳过。Fabric 和 Legacy Fabric 新增部分版本和前置检查。安装包基于 [39.10 发行源码](https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-39.10)。旧 Forge 兼容问题仍在排查。

**报错记录**　打开「设置 → 报错记录」可按时间查看最近 20 条游戏错误，点开单条即可复制。记录只保存在本机，清空记录不会删除存档。39.9 之前的错误无法补录。

**画面限制**　Android 37 模拟器测试中，26.1 至 26.1.2 的 Fabric + Iris 主菜单被黑块遮挡。1.21.6 至 1.21.11 有图形风险。26.2 至 26.4 仅可下载。测试光影包能输出指定色块，但地形显示不完整。建议先用 1.21.1 且不加光影。

## 本地 Mod、整合包与地图

- 先在「版本」安装游戏和对应的 Mod 加载器。从首页选好版本，打开「本地 Mod」选择加载器，再点「导入 JAR」。可以在「设置 → 管理与卸载 Mod」启用、停用或卸载。文件来自不可信来源时不要导入。
- **用文件管理器编辑**　退出游戏，在支持 Android 系统目录授权的文件管理器中添加目录。系统选择器左侧选择「Cheems Launcher」，打开如 `1.21.1-fabric` 的目录，点「使用此文件夹」并授权。该目录就是实例的 `mods`，可以放入 JAR 或 LITEMOD。后缀加 `.disabled` 表示停用。只对可信应用授权，它能改变游戏下次加载的代码。这个入口不包含存档和账号，卸载应用仍会删除应用私有数据。
- 「下载中心 → 世界」按版本显示精选地图，也可导入只含一个 Java 版世界的 ZIP。世界保存在当前实例，重名自动加序号。「整合包」支持 Modrinth 的 MRPACK，需匹配游戏和加载器版本，仅下载支持的客户端必需文件，不自动安装可选文件。建议在没有其他 Mod 的实例安装。

[历史版 cheems.38.2 APK](https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-38.2/Cheems-Launcher-cheems.38.2.apk) · [38.2 测试记录](TEST-REPORT-38.md)

在「安装组件 → 加载器」分别选择「Mod 加载器」和「光影加载器」。「Mod」管理前置组件，「光影」选光影包。只装加载器可不添加任何 Mod。启动时显示当前步骤和等待时间，等待画面期间按系统返回键可查看状态。ARM64 手机上的持续黑屏仍待验证。

cheems.37.1 至 cheems.39.1 可在「设置 → 检查更新」中升级。游戏列表按发布时间从新到旧显示，输入 `1.21.` 可查找同系列新版。在「设置 → 管理与卸载 Mod」可停用、启用或卸载单个 Mod。

[上一版 cheems.37.1 APK](https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-37.1/Cheems-Launcher-cheems.37.1.apk) · [测试记录](TEST-REPORT-37.md)

本分支从 [cheems.24 对照版本](https://github.com/Cheems-gta/Cheems-Launcher/tree/3c39a7942eedaa6c1bfb0694c96f5a0a578ea206) 分出，使用 cheems.23 的独立运行路径。测试包名为 `win.cheems.launcher.autonomous.stable`，可与基线并存。保留旧版与存档，两个应用不自动迁移游戏文件、正版档案或按键设置。清除数据或卸载会删除本应用的私有存档。

首次打开、只浏览下载详情或下载完尚未选中时，首页左侧留空。在「版本 → 已安装」点版本名称后才显示「开启你的世界」和对应的启动选项。重启保留手动选择，卸载当前版本后恢复留空。在「版本 → 游戏下载」点搜索框左侧的「正式版」切换分类，可选快照、愚人节、预发布、远古 Beta、远古 Alpha 和全部。直接搜索完整编号也能跨分类定位，例如 `24w14a`、`24w14potato`、`b1.7.3` 或 `a1.2.6`。

本次固定了 933 份 Mojang 版本清单，包含 104 个正式版、768 个快照及预发布条目、26 个 Beta 和 35 个 Alpha。874 个条目接入实验启动路径，另 59 个只开放文件下载。界面、文件检查和游戏运行分别记录。请保留存档备份，避免用其他版本直接覆盖世界。

在支持模组的版本中，在「加载器」点原版或加载器卡片选择版本。「光影加载器」按名称合并可用平台。「Mod」只列前置组件，「光影」选择光影包。可在底部「安装清单」查看将要添加的文件，然后点「下载游戏」。已安装的版本也可从这里切换。游戏和加载器组件校验完成后保存选择，Forge 系列首次启动还需处理客户端文件。

[上一版 cheems.34 APK](https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-34/Cheems-Launcher-cheems.34.apk) · [安装选项及实测报告](TEST-REPORT-34.md) · [预发布与源码](https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-34)

[上一版 cheems.33 APK](https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-33/Cheems-Launcher-cheems.33.apk) · [GitHub 预发布页与对应源码](https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-33)

[cheems.33 验证记录](TEST-REPORT-33.md) · [cheems.32.1 记录](TEST-REPORT-32.md)

选择只会新增组件。同一游戏和加载器的不同构建共用存档、Mod 和光影，重复安装不会替换已有的其他版本。若要关闭或移除已装组件，请到「本地 Mod」和「管理光影」操作。选择原版会回到独立的原版实例。

## 更新、卸载和跨版本存档

- 「设置 → 检查更新」会读取 Cheems 直连更新清单。发现新版时点「下载并更新」，在安卓安装窗口确认。更新不要求重新下载游戏。包名或签名不同的旧版需要单独保留，请勿先卸载旧版。首次使用更新功能可能需要系统确认安装权限。
- 「版本 → 已安装」中，点对应行的文件夹图标打开「跨版本存档」。先选择目标版本的加载器，再从存档库复制世界。世界复制后独立保存，原存档不被覆盖。系统不会自动迁移 Mod 或转换存档格式。请勿用旧版游戏打开较新版本的唯一存档。
- 点垃圾桶图标，确认后删除这一版的客户端、所有加载器实例、Mod、光影、设置、截图及资源包。该版本的世界移入应用内存档库。不会删除其他版本、共用依赖或下载缓存。清除应用数据或卸载整个启动器会同时清除存档库。
- 启动器只在游戏退出后允许复制世界、卸载版本或更新。构建与签名说明见 [Android 更新签名](audit/signing/README.md)。

## 使用

1. 请仅使用已获得许可的 Java 版游戏。在「版本 → 游戏下载」下载所需文件，点「开始游戏」后创建或选择本地昵称即可离线单人游玩。也可在首页先点「离线登录」。本地档案无须微软登录，不提供所有权证明或在线会话。多人入口由游戏管理，离线聊天保持关闭。正版服务器及 Realms 需要微软登录和相应账号权限。首次使用加载器请先联网准备。微软登录、已验证账号的离线身份、官方限时试玩分别保留。不同的本地昵称各有固定玩家 ID，重进世界请选原昵称、版本与加载器。
2. 「版本」可切换已安装列表和游戏下载。下载中心提供 Mod、光影、整合包和世界。首页底部保留版本和开始游戏。所有版本均在本机校验客户端、依赖和资源。下载列表推荐 1.21.1。1.21.6 到 1.21.11 放在列表末尾并标注图形兼容测试，部分驱动无法正确显示主菜单。使用 Java 21 运行原本要求 Java 17 的版本属于兼容性测试。
3. 首页可切换原版、Fabric、Legacy Fabric、Quilt 和适用版本的 Forge、NeoForge。加载器选择按版本保存，存档和模组目录各自隔离。打开「本地 Mod」，选加载器，首次联网准备后可以离线导入或卸载可信的 JAR。按安装器发布情况提供 22 个游戏版本的 86 份 Forge 配置和 18 个游戏版本的 70 份 NeoForge 配置，尚未全部完成进游戏测试。首次使用会下载依赖并在本机生成客户端，请预留时间和空间。实测范围以本版报告为准。测试安装包与 .24 至 .32.1 分开安装，不会自动迁移旧数据。

4. 下载中心的光影 ZIP 经长度和 SHA-512 校验后保存到所选加载器实例的 shaderpacks 文件夹。在「管理光影」可导入、选择、关闭、删除光影包。提供 80 组 Iris 或 Oculus 安装清单。使用 Forge 时也可通过「导入 JAR」手动导入适配该 Forge 版本的 OptiFine，避免与 Oculus、Embeddium、Rubidium 同开。未打包 OptiFine。原版不读取这些实例的 Mod 和光影。

## Cheems 经典按键

从游戏中点「背包」后保留经典动作键。主菜单和选世界时默认收起动作键，点右上山形图标可以展开或收起。自定义布局沿用原有绑定，缺少键盘时可到「设置 → 虚拟按键编辑器 → 补回键盘」，调整位置后保存。

默认位置沿用 [Cheems 独立触控原型](https://github.com/Cheems-gta/Cheems-Launcher/blob/6d250be4baa6ad06d4914009dfdfa6f368bb042d/app/src/main/java/win/cheems/independent/TouchActivity.java)。直接点按或横滑物品栏选格。推左下摇杆前进，右侧按住疾跑，松开释放 Ctrl。使用预设疾跑键的受支持实例会一次性开启游戏内自动跳跃并将疾跑设为按住。自动跳跃也适用于普通前进，之后可在游戏内关闭。先点游戏文本框，再点左上「键盘」，确认写入时经 GLFW 传入文字。不会自动按回车。自定义布局优先，设置中的按键编辑器可恢复经典布局或切到扩展布局，保存后下次启动生效。两种预设由 Cheems 提供，均无需外部启动器或按键文件。

## ARM64 堆指针兼容

本版在应用清单使用 Android 的 [allowNativeHeapPointerTagging 兼容选项](https://source.android.com/docs/security/test/tagged-pointers)，针对含有「堆指针标签被截断」的原生 SIGABRT。该选项对整个应用生效，会减少系统检测部分原生内存错误的能力。本次保留原堆上限和 JRE。更新原生组件时应重新测试是否可以恢复系统默认标记。此选项不能修复所有原生崩溃，仍需在出现问题的 ARM64 手机上复测。构建同时检查源清单与签名 APK 中的合并清单。

## 远古版与快照

旧版客户端通过 [LWJGLX](https://github.com/BoyOrigin/lwjglx/tree/1ecad7a7939156810a0a1e1d4500b1d15ce35d3a) 和安卓 LWJGL 3 适配窗口。使用 LaunchWrapper 的版本单独建立 URLClassLoader，最早的五个 Alpha 使用各自的 RubyDung 入口。旧资源按官方索引恢复到当前实例的 resources 目录。早期客户端只按原版单人用途测试，不向它们发送微软令牌。早期版本、快照和愚人节版本不提供自动 Mod 加载器。Java 8、16、17 的游戏在内置 Java 21 上进行兼容测试，部分 26.1 系列和快照使用独立 Java 25。

## 加载器与渲染器

Forge 和 NeoForge 的 40 组游戏版本与加载器组合来自官方安装器，见 runtime/pin-forge.py。运行时由设备从上游下载并校验，应用不分发游戏 JAR 或安装器补丁。Iris、Oculus 等预设使用 Modrinth 项目提供的下载 URL 和摘要，按需从上游下载。

较新的图形管线和光影模组在支持 Vulkan 1.1 的 Android 10 及以上设备尝试 Mesa Zink。初始化失败回退 MobileGlues。兼容模式可跳过 Zink。Mesa 二进制来自 [固定版本的独立图形归档](https://github.com/AngelAuraMC/Amethyst-Android/blob/9423d6054115767b56de7ed0b83ed18fc1eba3c2/app_pojavlauncher/libs/kopper-zink-release.aar)，保留归档内 Mesa 许可证，不使用其他启动器的 Java 类或虚拟按键。

## 构建和边界

使用 [独立构建工作流](.github/workflows/autonomy.yml)。在 Linux 上准备 JDK 21、Flutter 3.50.1、Android SDK 和 NDK。设置 ANDROID_NDK_HOME、RUNNER_TEMP 和注册应用的公开 CHEEMS_MICROSOFT_CLIENT_ID。运行以下命令，目标必须是新目录。CI 使用 Android 开发证书。不同构建的证书可能不同。公开 APK 使用[固定发布证书](audit/signing/README.md)，应用内更新只接受与已安装应用签名一致的新版。

```bash
bash host/build.sh "$RUNNER_TEMP/app"
python3 host/verify-apk.py "$RUNNER_TEMP/app/build/app/outputs/flutter-apk/app-release.apk"
```

| 范围 | 实现与检查位置 |
| --- | --- |
| 版本、下载与账号 | cheems_ui/lib 内的 catalog、game_install、launch_preflight、browser_sign_in、microsoft_auth。启动前校验元数据、客户端及依赖。 |
| 启动核心 | [上游 HMCLCore 的参数及运算规则子集](host/hmcl/README.md)，由 LaunchArguments 调用。未引入桌面启动器全套服务。 |
| Android 与 Java | CheemsActivity 通过一次性同 UID Binder 将参数交给独立的 :game 进程。RuntimeStore 校验按 ABI 打包的 SHA-256，暂存解包并保留可恢复副本。bridge.c 调用 JNI_CreateJavaVM。 |
| 渲染与输入 | SurfaceView、window.c、GLFW 3.4 Null 平台适配、LWJGL 3.3.3、MobileGlues 和可选 Mesa Zink。GameControls 将触屏事件排入游戏线程队列。Surface 销毁时会请求关闭窗口，暂未实现同一游戏会话的热重绑。 |
| 诊断 | GameExitReport、GameCrashAnalysis、NativeCrashTrace 结合启动阶段、堆上限、Android 退出记录和可读取的崩溃线程。 |
| FCL 边界 | stability 目录及旧工作流只供历史对照。旧 Flutter 平台通道文件归档在 stability/legacy-ui，独立构建不读取它们。编辑器保留 FCL JSON 按键导入和样式字段。检查脚本核验 DEX、Flutter、资源及四个按架构和 Java 版本区分的运行包内的已知标记，无法单靠字符串证明所有源码的来源。 |

Java 8、17 独立运行包、其他加载器和原基线的所有渲染器尚未迁移。Android 37 模拟器结果只适用于相应 CPU 架构和测试档案。不能据此判断 ARM64 手机上原生状态 6 的具体根因。

走 MobileGlues 路径时，1.21.5 至 1.21.11 使用 MobileGlues 2.0.1 的图形库与单独缓存，LWJGL 对持久映射和 DSA 使用兼容路径。旧式固定功能渲染路径使用 GL4ES。见 [MobileGL-Dev 对应源码](https://github.com/MobileGL-Dev/MobileGlues/tree/99c5dbf69077621124bcd8ba97204aa295f7c955) 与 [许可证](host/notices/MobileGlues-LICENSE)。

## 许可

LWJGLX 的上游源码、MIT 许可和各源文件声明一并保留于 Java 21 运行包的 `lwjglx.jar`。构建时按 [固定摘要](runtime/build-lwjglx.sh) 校验源码和编译依赖。

见 [GPL-3.0](LICENSE) 和 [HMCL 上游附加条款](host/hmcl/LICENSE)。构建保留 HMCL 作者声明、JNA 授权及运行包中的第三方许可证。OpenJDK Android 来自 [AngelAuraMC](https://github.com/AngelAuraMC/angelauramc-openjdk-build)，图形和音频库来自 [固定提交的 Amethyst 组件](https://github.com/AngelAuraMC/Amethyst-Android/tree/9423d6054115767b56de7ed0b83ed18fc1eba3c2)，另见 [GLFW 构建与修改](runtime/build-glfw.sh)、[依赖校验](runtime/stage-graphics.sh) 和 [Fabric 运行时文件清单](cheems_ui/lib/fabric.dart)。应用与 Mojang 或 Microsoft 无隶属关系。
