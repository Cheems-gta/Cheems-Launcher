# Cheems Launcher · cheems.39.10

[下载 cheems.39.10 APK](https://updates.cheems.win/android/Cheems-Launcher-cheems.39.10.apk) · [对应源码](https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-39.10) · [逐版清单](docs/cheems-39/releases.md) · [38.2 对照记录](TEST-REPORT-38.md)

**应用内更新**　39.9 可在首页检查更新。若无法直连，请用相同签名的新版覆盖安装，勿卸载或清除数据。Gitee 分发仍待授权验证。

**Mod 导入检查**　同一实例的相同文件改名后再次导入会跳过。Fabric 和 Legacy Fabric 新增部分版本和前置检查。安装包基于 [39.10 发行源码](https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-39.10)。旧 Forge 兼容问题仍在排查。

**报错记录**　打开「设置 → 报错记录」可按时间查看最近 20 条游戏错误，点开单条即可复制。记录只保存在本机，清空记录不会删除存档。39.9 之前的错误无法补录。

## 39.10 Mod 导入检查

[发行源码 ce5d405](https://github.com/Cheems-gta/Cheems-Launcher/tree/ce5d4056c170fa357cf5bdd452907e6499da09aa) · [构建 50434528452](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50434528452) · [设备测试 b968b2d](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50434600591) · [签名及安装检查 fc615ca](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50435484586)

- 发行包延续 39.9 的运行层，版本号 1414，共 308,386,456 字节。SHA-256 为 `157748b2e9de9570918b73eec48a696e30096797185ac5e378dbd37491e96da3`。请按上面的发行源码链接复现，开发分支还含有未发布的图形实验。
- Java 检查 11 组，Flutter 测试 104 项通过。发布签名通过 [v2 与 v3 校验](docs/cheems-39/3910/signed.txt)。[归档检查](docs/cheems-39/3910/signed-check.txt)未命中已知 FCL 标记。GitHub 公开 APK 和对应源码包回读摘要与本地一致。
- Android 37 x86_64 模拟器用正式签名包全新安装、从 39.9 覆盖安装均显示首次使用界面。候选包另行验证 [1.21.1 原版主菜单](docs/cheems-39/3910/title.png)、系统文件选择器[导入 Fabric API](docs/cheems-39/3910/import-success.png)、[跳过改名副本](docs/cheems-39/3910/duplicate-skipped.png)、[停用](docs/cheems-39/3910/disabled.png)和重新启用。
- 本地 JVM 以只含声明文件的测试归档检查 160 个游戏版本与默认加载器组合，改名副本均未重复写入。46 个 Fabric 组合拦截测试中的版本不符、缺少必需依赖。仅检查已识别的声明，未覆盖所有依赖版本语法、嵌套层级或从外部写入的文件。
- ARM64 实机、世界长期运行以及各模组的实际兼容性待验证。旧 Forge 的 Java 反射兼容问题尚未修复。卸载应用可能清除应用私有数据，重新安装不能保证找回存档。
- 新版发布前核实了 GitHub 上 39.7 备份的完整摘要，仅移除该版的 19 个直连分段。39.8 和 39.9 保留。新版 19 段回读校验通过。撤下导入逻辑后，直连整包与签名 APK 逐字节一致，跨段请求返回 206，越界请求返回 416。旧客户端清单提交 de3dcf1。
- [应用内更新验证 31b798f](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50436159039)从公开签名 39.9 的[首页更新入口](docs/cheems-39/3910/available.png)安装 39.10，重启后[显示当前已是最新版本](docs/cheems-39/3910/current.png)。应用 UID、测试存档、模组、光影和设置样本均保留，报错记录复制、取消清空及确认清空检查通过。

## 39.9 本机报错记录

[源码 429bf04](https://github.com/Cheems-gta/Cheems-Launcher/commit/429bf04401948f3fee5a9b91cdf5a259ffd63890) · [构建 50068882226](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50068882226) · [签名](docs/cheems-39/399/signed.txt) · [APK 检查](docs/cheems-39/399/signed-check.txt) · [运行模块清单](docs/cheems-39/399/inventory.txt)

- 版本号 1413，安装包 308,370,072 字节，SHA-256 `9576753cd5e192b81266c3dee3a3dcb93ecbcf1a7c5047dd7a394670e39270bf`。104 项 Flutter 测试及 Java 检查通过。[发布 e25a931](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50070496119)核对来源、证书、校验值和对应源码。
- 设置中的报错记录来自安卓启动准备、游戏进程报错弹窗和启动器收到的异常退出。每次启动按时间标识去重，最多保留 20 条。内容包括可用的错误摘要、阶段、设备和实例信息。未保存原始日志、账号凭据或启动参数。支持复制单条和二次确认清空，记录不随备份同步。
- 两个独立 JVM 并发读写 200 条模拟记录，重新打开后保留最近 20 条，清空后再次打开为空。Flutter 覆盖横屏详情、复制、取消清空、确认清空与读取失败重试。
- 历史版本不补录。若启动器与游戏同时被强制终止、磁盘写入失败或系统未交付退出结果，记录可能缺失。不涵盖所有网络错误、启动器自身崩溃或没有退出的卡死。本次未调整游戏加载逻辑，ARM64 真机与游戏稳定性待验证。
- 按授权仅删除 39.6 的 19 个直连分段，先核对了 GitHub 保留副本的哈希。旧客户端更新清单 2361ade。39.9 导入期间部分请求曾返回 404，重试后全部 19 段校验成功。撤下临时导入逻辑后，直连整包逐字节一致，跨段请求返回 206 且内容一致，越界请求返回 416，随后切换首页更新清单。GitHub 的 APK 与源码回读一致。
- [Android 37 模拟器 ce74691](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50070990825) 从公开 39.8 [应用内升级](docs/cheems-39/399/available.png)，确认版本号 1413，重启[检查更新](docs/cheems-39/399/current.png)成功，应用 UID、存档、Mod、光影和设置样本保留。使用 x86_64 模拟器触发[游戏会话失效](docs/cheems-39/399/session-error.png)，关掉弹窗并强制重启后可见[报错记录](docs/cheems-39/399/history.png)，点击[复制记录](docs/cheems-39/399/detail.png)，[取消清空](docs/cheems-39/399/confirm.png)后内容保留，确认清空并再次重启后[列表为空](docs/cheems-39/399/empty.png)。复制内容由 Flutter 测试验证。模拟器日志中出现图形缓冲区警告，未影响本次界面测试。未启动真实游戏客户端或模拟原生进程崩溃。

## 39.8 更新仓库迁移

[源码 d62004d](https://github.com/Cheems-gta/Cheems-Launcher/commit/d62004d82b0f67c656559e2ead681da0d4a4672a) · [构建 50009302532](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50009302532) · [签名](docs/cheems-39/398/signed.txt) · [APK 检查](docs/cheems-39/398/signed-check.txt) · [运行模块清单](docs/cheems-39/398/inventory.txt)

- 版本号 1412，安装包 308,370,072 字节，SHA-256 `97b61023016efe51cb33a707289ab3c6542c4eba932e438d011dbd4d6818a0e0`。102 项 Flutter 测试和 Java 检查通过。游戏运行层未改动。
- 最初[发布任务](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50010750015)创建发行版时出现 403，改用现有授权建立标签和草稿。[上传 e4737fe](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50011079490)随后通过签名及来源验证。发布后，APK 和对应源码回读相同。更新清单 1c8d83f。
- 保留 GitHub 原发行版，按授权移除直连服务器上 39.5 的 19 个缓存分段。39.6、39.7 均仍可访问。39.8 上传到 KV 后回读 19 段，切换清单前验证 200 整包、206 跨段内容与 416 越界响应，全部符合预期。
- 客户端与同步任务现使用公开仓库 Cheemsvery/cheems-updates。独立定时任务每 5 分钟检查，关闭公开地址。5 项 Node 模拟测试和 4 项 Python 测试通过。签名包拆为 4 卷后按顺序合并，内容与原包一致。未检测到写入授权，Gitee 分发、国内网络、ARM64 真机仍待验证。详见[发布流程](updates/service/README.md)。
- [真实更新流程 7d68b40](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50011452801)通过。Android 37 x86_64 模拟器安装公开 39.7，点击[首页更新](docs/cheems-39/398/available.png)，经 Cheems 直连[下载](docs/cheems-39/398/downloading-1.png)，在系统安装器确认，重启后[复查 39.8](docs/cheems-39/398/current.png)。用户 ID、存档、Mod、光影和设置样本保留。未使用真实玩家存档。

## 39.7 双线路更新客户端

[源码 7022bef](https://github.com/Cheems-gta/Cheems-Launcher/commit/7022bef36e4b5f356e95b9411d8f4d6f9d2c0796) · [构建 50005800833](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50005800833) · [签名](docs/cheems-39/397/signed.txt) · [APK 检查](docs/cheems-39/397/signed-check.txt) · [运行模块清单](docs/cheems-39/397/inventory.txt)

- 版本号 1411，安装包 308,370,072 字节，SHA-256 `ab967ed9b586624e717ed24da731d372336cea201a366d8d17779259a657b1b3`。通过 101 项 Flutter 测试及 Java 检查。运行层未更改。
- [模拟线路测试 abbb421](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50006678224)通过中断续传和忽略范围请求两种情况。4 项 Python 同步测试通过，39.6 和 39.7 的四个分卷各自合并后与原签名包完全一致。
- [发布 e054612](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50007247215)安装包和对应源码回读一致。Cheems 存储 19 个区块核对通过，切换到纯 KV 服务后回读 200 整包、206 跨区块内容一致，越界 416。清单提交 c8ae204。
- [Gitee 同步任务](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50007247203)因缺少仓库密钥而跳过发布。Gitee 仓库尚未通过匿名访问验证。真实 Gitee 下载、ARM64 手机、国内不同网络待验证。详见[发布流程](updates/service/README.md)。
- [覆盖测试 798fde3](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50007621718)在 Android 37 x86_64 模拟器通过。公开 39.6 在[首页发现升级](docs/cheems-39/397/available.png)，通过 Cheems 原线路[应用内下载](docs/cheems-39/397/downloading-8.png)，在安卓安装器确认后重启进入 [39.7](docs/cheems-39/397/current.png)，复查用户 ID 和四种测试文件。未使用 Gitee 或实际玩家存档。

## 39.6 应用内直连与断点续传

[源码 1c020f6](https://github.com/Cheems-gta/Cheems-Launcher/commit/1c020f6bbf9a4daa23e04dc4b30e660fb9c80317) · [构建 49972711184](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49972711184) · [签名](docs/cheems-39/396/signed.txt) · [APK 检查](docs/cheems-39/396/signed-check.txt) · [运行模块清单](docs/cheems-39/396/inventory.txt)

- 版本号 1410，安装包 308370072 字节，SHA-256 `a164ad1abe9525d86e0783a6d0b293771a5a2fa9b8e659100c4ee75b518b7f08`。未改动游戏运行层。
- 客户端只接受同域 HTTPS 清单及分段响应，拒绝跳转。中断后按本地长度续传，错误分开报告。Android 仍须验证整包、签名、包名和更高版本号。
- [正式下载代码联网测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49972801392)使用公开 39.5 包，模拟旧版版本号，实际关闭并重建 HTTP 客户端。从第 9,252,435 字节继续，19 次请求后整包摘要一致。ARM64 真机和各运营商网络待验证。

**画面限制**　Android 37 模拟器测试中，26.1 至 26.1.2 的 Fabric + Iris 主菜单被黑块遮挡。1.21.6 至 1.21.11 有图形风险。26.2 至 26.4 仅可下载。测试光影包能输出指定色块，但地形显示不完整。建议先用 1.21.1 且不加光影。
- [构建 49972711184](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49972711184)通过 96 项 Flutter 测试和 Java 检查。[发布 562c1ed](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49973752006)验证证书后公开安装包及对应源码，分别回读比对一致。兼容旧版的更新清单为 1c6c08e。
- 更新域名只绑定独立 Worker。新包 19 段全部验证后移除了临时导入代码。纯 KV 服务在切换清单前后两次返回 HTTP 200，308,370,072 字节逐字节相同。跨段请求 768374 至 17890264 返回 HTTP 206 和正确的 17,121,891 字节，越界返回 416。未跟随重定向。
- [Flutter 联网子任务](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49973953912/job/154038725181)模拟本机版本号 1407，用实际清单和下载代码获取 39.6，在第 9,252,462 字节关闭客户端，重建后从原位置续传并通过 SHA-256 校验。
- 上述工作流的独立命令行下载步骤以及[第二次尝试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49974093341/job/154039182071)收到 403，响应包含 `cf-mitigated: challenge`，Cloudflare 报告 Bot Fight Mode 触发验证。这两次命令行下载未进入安装步骤。未关闭全站防护。应用不能自动完成人机验证，各地网络可达性和速度仍需实测。
- [同一下载文件的覆盖安装测试 ce3fe24](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49974205166)通过。Flutter 联网测试用正式代码在 9,252,453 字节处暂停并续传，校验 APK 后在 Android 37 x86_64 模拟器以 adb install -r 将公开 39.3（1407）覆盖为 39.6（1410）。用户 ID 不变，测试存档、Mod、光影和设置四个样本文件内容保留。点击[首页](docs/cheems-39/396/home.png)的「检查更新」，显示[当前已是最新版本](docs/cheems-39/396/current.png)。安装测试用样本文件，不涉及实际世界的读写。39.6 向后续版本的系统安装确认、ARM64 手机及中国大陆网络待验证。

## 本地 Mod、整合包与地图

- 先在「版本」安装游戏和对应的 Mod 加载器。从首页选好版本，打开「本地 Mod」选择加载器，再点「导入 JAR」。可以在「设置 → 管理与卸载 Mod」启用、停用或卸载。文件来自不可信来源时不要导入。
- **用文件管理器编辑**　退出游戏，在支持 Android 系统目录授权的文件管理器中添加目录。系统选择器左侧选择「Cheems Launcher」，打开如 `1.21.1-fabric` 的目录，点「使用此文件夹」并授权。该目录就是实例的 `mods`，可以放入 JAR 或 LITEMOD。后缀加 `.disabled` 表示停用。只对可信应用授权，它能改变游戏下次加载的代码。这个入口不包含存档和账号，卸载应用仍会删除应用私有数据。
- 「下载中心 → 世界」按版本显示精选地图，也可导入只含一个 Java 版世界的 ZIP。世界保存在当前实例，重名自动加序号。「整合包」支持 Modrinth 的 MRPACK，需匹配游戏和加载器版本，仅下载支持的客户端必需文件，不自动安装可选文件。建议在没有其他 Mod 的实例安装。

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

### 39.1 复测和覆盖更新

[版本界面测试 21424de](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49679975323) 覆盖 933 个目录条目。新增加载器尚未选择时的光影选项检查，同名引擎仅出现一次。[1.21.1 页面](docs/cheems-39/391/grouped.png)中的 Iris 和 OptiFine 分别用于自动安装和手动导入。

[Android 37 x86_64 测试 d0bb3d2](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49679875590) 的 21 个任务中，20 个脚本成功，1 个下载失败。检查这 20 个任务的实际画面后，只有 17 个主菜单可见。另用[公开 APK 复测 5d0e3f8](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49681610021)，并用[新的按钮检测 5fdf86e](https://github.com/Cheems-gta/Cheems-Launcher/commit/5fdf86e32a791fec07e4da1dc579970691198ad2)复核主菜单截图。能点击不可见的退出按钮不算画面正常。

| 组合 | 核查结果 |
| --- | --- |
| Legacy Fabric 0.16.14 | [1.7.10](docs/cheems-39/391/picklegacy7.png)、[1.8.9](docs/cheems-39/391/picklegacy8.png)、[1.12.2](docs/cheems-39/391/picklegacy12.png)、[1.13.2](docs/cheems-39/391/picklegacy13.png) 启动记录包含加载器且可见主菜单 |
| Fabric + Iris | 1.16.5、[1.17](docs/cheems-39/391/pickiris170.png)、1.17.1、1.18、1.18.1、1.18.2 可见主菜单。1.17 未外加 Sodium |
| 1.21.1 空 Mod 目录 | [NeoForge 21.1.268](docs/cheems-39/391/pickneoforge.png) 和 [Quilt 0.29.2](docs/cheems-39/391/pickquilt.png) 创建并保存世界 |
| 1.21.1 Forge 52.1.20、1.21.1 Fabric + Iris + BSL、1.20.1 Forge + Oculus | 主菜单可见。检查了 OptiFine 导入提示与取消，未加载实际 OptiFine |
| 自制光影包 | [1.21.1 Iris](docs/cheems-39/391/pickrender.png)、[1.20.1 Oculus](docs/cheems-39/391/pickrenderforge.png) 能进世界、输出预期双色标记并保存，地形未正常显示，画面验收失败 |
| 新版 Fabric + Iris | [26.1](docs/cheems-39/391/pickiris260.png)、[26.1.1](docs/cheems-39/391/pickiris261.png)、[26.1.2](docs/cheems-39/391/picknewiris.png) 不再因缺失回调退出，但背景倒置，菜单被黑块遮挡。仅安装 Fabric 的 26.1.2 首次下载失败，[公开包重试](docs/cheems-39/391/picknew.png)下载成功，仍有相同图形问题 |

[发布 ab27590](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49680973439) 后匿名下载 APK 得到 HTTP 200，安装包及源码压缩包均与构建端逐字节一致。更新清单提交为 3831d48。[覆盖升级验证](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49682083620)从 [38.2 检查更新](docs/cheems-39/391/available.png)，通过 Android 安装器覆盖至 [39.1](docs/cheems-39/391/current.png)，应用报告已是最新版本。测试使用干净模拟器，未验证含大量真实存档的迁移。

上述结果不涵盖 ARM64 手机、微软账号登录、联机、全部世界重载、连续十次启动或半小时稳定性。

### 隔离图形对照

[实验源码 74d2108](https://github.com/Cheems-gta/Cheems-Launcher/tree/74d2108df90ecb8f25b087d67a471aa1d906b9e9) 仅用于模拟器。[构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49721083528)成功，[16 组实验](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49721158682)使用[脚本 3b869ea](https://github.com/Cheems-gta/Cheems-Launcher/tree/3b869ea21d725df66fbc6cb593bfd9308f6c60ff)。八种配置分别测试 26.1.2 Fabric + Iris 主菜单与 1.21.1 Fabric + Iris 自制光影包。

| 图形配置 | 26.1.2 菜单 | 1.21.1 世界 |
| --- | --- | --- |
| MobileGlues 旧库、2.0.1.1 取消扩展过滤、展开多次绘制、GL 3.3 配置、原始 Zink 回退 | 均无有效按钮 | 五组均有预期双色标记，但未看见正常地形 |
| 开启直接状态访问 | 按钮不可见 | 光影渲染管线创建失败 |
| Zink 强制 3.3 核心与兼容模式 | 均无有效按钮 | 日志显示 EGL 初始化成功，截图仅有纯色或黑屏 |

本轮没有通过画面验收的候选，未把这些配置、驱动选择开关或实验包加入应用更新。

## cheems.39.2 首页更新

[源码 2119c87](https://github.com/Cheems-gta/Cheems-Launcher/tree/2119c87dbe27038851b5aea033ab95724df89a98) 的 [构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49722535061)通过 89 项 Flutter 测试与 Java 检查。已同意协议后，进入首页会异步检查 GitHub 的小型更新清单，回到前台检查间隔至少 15 分钟。首页手动检查不受间隔限制。没有网络时不弹错误提示，不下载 APK。选择「下载并更新」后仍由安卓确认安装。设置页入口保留。

本次未改动游戏运行层。版本号 1406，[签名证书](docs/cheems-39/392/signed.txt)与 39.1 一致，[DEX 类](docs/cheems-39/392/inventory.txt)和[运行包](docs/cheems-39/392/signed-check.txt)审计通过。安装包大小 308083163 字节，SHA-256 为 `2e96f266246c0e002176df4df8e566ee7cc5e2abfb62523dce22b934ccf37d36`。

[发布 9c29321](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49723741251) 后匿名下载安装包返回 HTTP 200。逐字节对比签名 APK 和对应源码压缩包均一致，随后在 [6face74](https://github.com/Cheems-gta/Cheems-Launcher/commit/6face74fc89637969401009ca67c2fa3e84c4360) 更新应用清单。GitHub 节点可能缓存清单约 5 分钟。

[端到端覆盖更新 d9dd31e](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49723772212) 在 Android 37 x86_64 模拟器通过。先装 GitHub 公开的 39.1，从[设置检查更新](docs/cheems-39/392/available.png)，下载后经安卓安装器覆盖至 39.2。通过[首页右上角](docs/cheems-39/392/home-entry.png)打开[应用内弹窗](docs/cheems-39/392/current.png)，确认已是最新并返回首页。应用 UID、测试存档、Mod、光影及设置文件均保留。出现新版本时的首页按钮用模拟清单做了 Flutter 测试。39.2 升至后续版本的完整安装流程、真实手机和真实存档迁移仍待验证。

## cheems.39.3 版本列表

[源码 219df94](https://github.com/Cheems-gta/Cheems-Launcher/tree/219df94fd2f4d9988cbc92c8bcc382c7267ccc97) 调整 1.21.6、1.21.7、1.21.8、1.21.9、1.21.10 和 1.21.11 的版本行。「游戏下载」显示正式版和加载器，「已安装」显示勾选图标和安装状态。安装详情仍提示部分设备主菜单可能出现黑块或倒置。没有变更渲染库、游戏启动参数或版本支持范围。

[构建 49726394227](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49726394227) 通过 90 项 Flutter 测试及 Java 检查。逐项检查了六个版本的下载与已安装状态、图标、文案和操作按钮，另检查安装页的提示范围。版本号 1407。[签名](docs/cheems-39/393/signed.txt)与 39.2 相同。已检查 [DEX 类](docs/cheems-39/393/inventory.txt)和[运行包](docs/cheems-39/393/signed-check.txt)。APK 大小 308083163 字节，SHA-256 为 `02e9e582d5ec6d0b99583ff17b42607176b9f673b567f41c51e049355e1bb2b8`。

[Android 37 模拟器检查 70d6d13](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49726499376) 通过 7 组。逐一搜索 [1.21.6](docs/cheems-39/393/1.21.6.png)、[1.21.7](docs/cheems-39/393/1.21.7.png)、[1.21.8](docs/cheems-39/393/1.21.8.png)、[1.21.9](docs/cheems-39/393/1.21.9.png)、[1.21.10](docs/cheems-39/393/1.21.10.png) 和 [1.21.11](docs/cheems-39/393/1.21.11.png)，检查列表和[安装页提示](docs/cheems-39/393/install-details.png)。另按 `1.21.` [搜索正式版](docs/cheems-39/393/later-releases.png)，确认新版本在前，[1.21.11 原版下载并校验完成](docs/cheems-39/393/verified.png)。这次没有启动游戏，不能据此判断主菜单和世界渲染是否正常。

[发布 d727b22](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49727448269) 后，公开下载 APK 返回 HTTP 200，SHA-256 与签名构建一致。源码归档对应 219df94。[应用更新清单 656c57f](https://github.com/Cheems-gta/Cheems-Launcher/commit/656c57fca0786654d06bb7d8178168f088f0d158) 已上线，公开读取与提交内容相符。

**39.2 → 39.3 首页覆盖更新**　使用公开的 39.2 安装包和线上清单，在两台全新 Android 37 x86_64 模拟器上分别验证。

- [首次检查](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49727890081/attempts/1)在 70 秒内未看到新版按钮，[首页仍显示「检查更新」](docs/cheems-39/393/home-first-check.png)。原因未确认。[相同提交 d2df7b9 重测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49727890081/attempts/2)通过，从[更新 39.3](docs/cheems-39/393/home-available.png)打开[下载并更新](docs/cheems-39/393/available.png)，由系统安装器完成更新，重启后[确认已是最新版本](docs/cheems-39/393/current.png)。
- [手动检查 579c559](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49728579964)通过。在飞行模式进入[首页](docs/cheems-39/393/home-offline.png)，恢复网络后直接点「检查更新」，确认[出现 39.3](docs/cheems-39/393/manual-available.png)并完成安装。

两次成功安装均检查了版本号从 1406 升到 1407，应用 UID 未变，存档、Mod、光影及设置目录下的四个测试文件内容仍在。尚未验证 ARM64 实机、真实存档读写及游戏内画面。

## cheems.39.4 经典虚拟按键与自动跳跃

[源码 4d89732](https://github.com/Cheems-gta/Cheems-Launcher/tree/4d89732f532795fff3cd5ac1953f71b233069204) 恢复 Cheems 经典布局的八个按键，保留摇杆与直接点选、横滑物品栏。点「背包」后仍显示动作键，点山形图标可收起。扩展布局保留「聊天」，补回「键盘」。自定义布局可在编辑器单独补回键盘。按键布局变更不改变账号的聊天权限。

推摇杆前进，按住疾跑键发送 Ctrl，松开释放。使用预设疾跑键时，支持的实例首次在 39.4 启动会将游戏选项设为 `autoJump:true` 和 `toggleSprint:false`。游戏根据前方落差、头顶空间和玩家状态判断能否跳上去，普通前进时也可以触发。之后可在游戏内调整这两个选项。未修改角色移动速度或反复发送空格键。

[构建 49740066984](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49740066984) 通过 91 项 Flutter 测试和 Java 检查。TouchOptionsCheck 覆盖新实例、已关闭自动跳跃的旧实例、不同换行、保留其他键位、重复启动不覆盖后续设置、旧版和符号链接。Android 版本号 1408，[签名证书](docs/cheems-39/394/signed.txt)与 39.3 一致。已检查 [DEX 类](docs/cheems-39/394/inventory.txt)和[运行包](docs/cheems-39/394/signed-check.txt)，未发现既有 FCL 运行标记。APK 大小 308083163 字节，SHA-256 为 `87ece5ae41f6cade549874bb85c773e1d3da5a3995e10bad9728c69e3fa92955`。

[Android 37 x86_64 模拟器 2ef99f1](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49740350548) 两组通过。1.21.1 原版创建的存档名为 [New WorldCheems](docs/cheems-39/394/ime-confirmed.png)，物品栏点选和横滑依次选中 5、9、1 格。[背包](docs/cheems-39/394/inventory.png)中保留按键，山形图标可收起，关闭背包后[恢复游戏](docs/cheems-39/394/resumed.png)。

在一次性测试世界中放置一格高的[测试台阶](docs/cheems-39/394/before-step.png)，重新进世界后双指推摇杆和[按住疾跑](docs/cheems-39/394/running.png)，未按跳跃。角色[落在高一格的平台](docs/cheems-39/394/after-step.png)，游戏统计疾跑 2349 厘米、跳跃 1 次。测试用数据包和双指探针不随应用发布。ARM64 手机、不同地形及其他版本的操作仍待验证。

[39.3 → 39.4 首页覆盖安装](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49779924389) 通过。测试脚本 a8e3243 检查了 UID 和测试数据文件。39.4 发布提交为 290abbe，更新清单为 3be48b4。

## cheems.39.5 本地 Mod 与旧版加载器

### 构建和安装包

[源码 bf150ea](https://github.com/Cheems-gta/Cheems-Launcher/tree/bf150eaa4094b947a567de33d8ffc072e5f6225d) · [构建 49955766789](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49955766789) · [证书](docs/cheems-39/395/signed.txt) · [运行包检查](docs/cheems-39/395/signed-check.txt) · [DEX 清单](docs/cheems-39/395/inventory.txt)

- 93 项 Flutter 测试、Java 检查与 Android 构建通过。应用版本号 1409，签名与 39.4 一致。APK 308370072 字节，SHA-256 为 `2147399e0e47a634a59d4a767e9a16b75504b98a428b0e74992c0cbe2f05437c`。
- ARM64 和 x86_64 各含两套 Java 运行包。未检出既有 FCL 包名、桥接或旧 app_runtime，保留 6 个 HMCL 类。标记扫描不能证明每一行代码的来源，第三方库和许可仍见 README 及随包说明。
- 819619a 改用系统文档选择器，分块读入独立临时目录，关闭或取消不安装。410b7ae 增加仅公开 Mod 的系统文档提供程序、整合包与世界。无全盘读写权限。第三方写入不会经过启动器的 Mod 格式检查，授权和导入均限可信来源。此目录不是卸载后可保留的备份。
- 首轮 [Android 37](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49781516122) 复现 Forge 的旧反射接口缺失、LiteLoader 的 InvalidActivityException 缺失和 1.8.9 启动中断。[第二轮](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49783041538) 首次授权探针点错弹窗标题。1ed0771 补齐旧 Java 接口并限制 Forge 适配范围，[复测 d59fb85](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49784955393) 通过 1.12.2 三个加载器和[光影下载](docs/cheems-39/395/shader-installed.png)。1.8.9 仍使用旧版日志调用，f1d6216 在实例临时目录适配 LiteLoader 的两个日志类，保留原始下载和现用 Log4j。
- [f1d6216 的复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49786179497) 暴露 1.8.9 与 1.11.2 的其他类仍引用旧 Booleans 接口，1.10.2 选择脚本误用 SNAPSHOT。bf150ea 补充接口并匹配不带 SNAPSHOT 的文件。用清单中的 SHA-256 与大小核对全部 11 份 LiteLoader，按运行时的 ASM 9.7.1 验证 [8 份旧日志适配和 3 份保留原样](docs/cheems-39/395/LiteLogCheck.java)。[文件测试](docs/cheems-39/395/LiteFilesCheck.java) 对每个版本验证含中文名的合成 .litemod 导入、列出、停用、恢复、卸载及损坏文件拒绝，没有执行第三方 Mod 代码。

### 安卓验证

在 Android API 37、x86_64 模拟器上运行同一构建的 CI APK，发布时改用稳定证书签名。参见[文件、内容和旧版启动测试 16cbb87](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49955830098)和[其余七个 LiteLoader 版本 d0169e6](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49956312662)。

- 独立应用通过系统选择器从[侧栏](docs/cheems-39/395/roots.png)进入[实例列表](docs/cheems-39/395/instances.png)，授权 [1.21.1-fabric](docs/cheems-39/395/folder.png)，成功新建测试文件、写入、改名、读回校验并删除。[授权后结果](docs/cheems-39/395/external-write.png)。未在 MT 管理器本身实测。
- [Voidblock 地图](docs/cheems-39/395/world-2.png) 连续下载导入两次后保存两份 level.dat。[本地 MRPACK](docs/cheems-39/395/pack-installed.png) 安装并检查 Fabric API 的 SHA-256 和配置文件内容。未进入下载的世界，也没有验证任意远程整合包启动。
- 飞行模式下先取消选择，再从[系统文件选择器](docs/cheems-39/395/document-picker.png)导入 Fabric API 0.116.5+1.21.1。返回启动器后[显示安装成功](docs/cheems-39/395/import-success.png)，校验目录与 SHA-256 正确，再[停用](docs/cheems-39/395/disabled.png)并重新启用。没有用户手机上的崩溃栈或原 Mod 文件，无法确认原先闪退的唯一原因。
- 两批共 16 项检查通过（9 + 7）。13 个加载器组合均通过应用内选择和安装加载器、离线启动、日志匹配、主菜单显示、点退出并正常返回 Cheems 的检查。模拟器预置了经校验的游戏基础文件。
  - Minecraft 1.12.2 的 [Forge 14.23.5.2860](docs/cheems-39/395/pickforge12.png) 与 [Legacy Fabric 0.16.14](docs/cheems-39/395/picklegacy12.png)。
  - LiteLoader 的 1.8、[1.8.9](docs/cheems-39/395/picklite8.png)、1.9、1.9.4、1.10、1.10.2、1.11、1.11.2、1.12、1.12.1、[1.12.2](docs/cheems-39/395/picklite12.png)。
- 未验证组合加载器、实际第三方 .litemod 进入世界、用户手机与自有 Mod。Cleanroom 尚未适配。未改微软登录。本轮未重新验收正版账号、多人、长时间游玩、保存重进或连续启动 10 次。不能据此推断任意版本、Mod、整合包和设备均可运行。

### 39.4 更新至 39.5

[发布任务 636bd62](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49957544176) 发布 APK、源码和摘要。公开链接下载的 APK 和源码包与验证文件逐字节一致，随后由 f1b700c 更新首页清单。

[公开版本覆盖测试 6e73584](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49957569533) 通过。在 Android 37 x86_64 模拟器安装公开 39.4，通过[首页提示](docs/cheems-39/395/home-available.png)下载 39.5，经系统安装界面覆盖至 1409，再次检查显示[当前版本](docs/cheems-39/395/current.png)。升级前后 UID 一致，1.21.1-fabric 下存档、Mod、光影和选项四份测试文件内容未变。此项验证数据保留，未执行真实世界读档。
