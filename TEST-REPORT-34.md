# Cheems Launcher · cheems.34 · 自定义安装

[直接下载 APK](https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-34/Cheems-Launcher-cheems.34.apk) · [预发布页与源码](https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-34) · [应用提交 2fbb731](https://github.com/Cheems-gta/Cheems-Launcher/commit/2fbb731677468f98beacb0eb31a74f6a0532b724) · [构建记录](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246516369)

测试包 win.cheems.launcher.autonomous.v34，内部版本 1393。可与 cheems.33 并存。请保留原应用，旧存档、账号、按键、Mod 和光影设置不会自动迁移。

## 安装方法

1. 在「版本 → 游戏下载」点版本号。原版单独启动，不读取加载器实例的模组和光影。
2. 选加载器，点「加载器版本」右边的数字，在列表中选具体构建。默认选项沿用 cheems.33。各游戏版本独立记录当前选择。同一游戏和加载器的不同构建共用实例，切换构建前注意已装模组的版本要求。
3. 在「前置 Mod」中点项目名称选择版本，或选择「不添加」。选择 Architectury API 时会为需要的组合补充 Fabric API。Quilt API 和 Fabric API 互斥。前置列表按游戏及加载器筛选，未包含所有第三方 Mod。
4. 「光影」可只装引擎，也可选择 BSL 或 Complementary Reimagined 一起安装并启用，界面会列出将要添加的文件。Iris 或 Oculus 由游戏版本及加载器决定。如果暂无方案，不自动安装。OptiFine 仍需自行提供兼容的 JAR。
5. 点「下载游戏」。已安装游戏可点「安装加载器」或「安装所选组件」。依赖校验完成后保存启动选择。首次运行 Forge 系列仍需处理客户端文件。安装页只添加文件，不覆盖已有的其他版本。「不添加」不会卸载以前的文件，可从「本地 Mod」和「管理光影」手动管理。

## 可选范围

继续使用 1.19 到 1.21.11 的 24 个正式版，共 88 种游戏与加载器组合。本轮扩展每种组合内部的选择，无新增 Minecraft 游戏版本。

| 加载器 | 游戏版本数 | 每个游戏版本可选的加载器构建 |
|---|---:|---|
| Fabric | 24 | 1.21.5 及以前 20 个，1.21.6 起 11 个 |
| Quilt | 24 | 7 个 |
| Forge | 22 | 2 或 4 个，共 86 份安装配置 |
| NeoForge | 18 | 2 或 4 个，共 70 份安装配置 |

- [具体加载器版本](cheems_ui/lib/loader_revisions.dart) 与 [默认版本](cheems_ui/lib/catalog.dart) 一起决定可选范围。启动时使用所选版本的依赖，Forge 系列同时切换客户端处理步骤和 JVM 参数。
- 前置 Mod 中 Fabric API 覆盖 48 组，Quilt API 覆盖 11 组，Architectury API 覆盖 71 组，Cloth Config 覆盖 79 组。这些数字相互重叠。
- 65 种组合提供自动光影安装，其中 Iris 58 组、Oculus 7 组。其余 23 组不提供自动光影安装。安装选项是固定的可校验清单，并非上游的全部历史构建。配置可选不代表游戏实测通过。

## 验证记录

- [第一轮](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246026811) 的界面测试等待异步资源解码超时。[第二轮](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246265190) 中，小屏滚动完成前点击 BSL 未命中。已改用真实异步资源装载，收紧选项间距，并在点击前检查可触达性。
- [文件核对工具 0c0e92b](https://github.com/Cheems-gta/Cheems-Launcher/blob/0c0e92b68c60c07741f0e6f6fd4a6692df376b03/audit/check-install-options.py) 以 --download 运行，354 个唯一地址均通过文件大小、摘要及 ZIP 校验。按类型检查模组声明或光影目录。
- 核对 156 份 Forge 系列配置共 1,342 个文件路径。新增 116 个上游安装器和另外 545 个依赖均已下载并比对摘要。没有把游戏客户端或这些第三方模组打包进 APK。
- 最终 69 项 Flutter 测试与 7 组 Java 检查通过。已核对 Android 签名、Cheems 山形图标、堆指针兼容设置、APK 的 SHA-256 和源码包对应提交号。DEX 有 37 个 Cheems 运行类和 6 个 HMCL 类，未发现 com/tungsten/fcl 或 com/mio 类。两份 ABI 运行包各 284 项，未检测到既有 FCL 标识。此结论限于已检查的标识，仍使用开源第三方运行组件。
- APK 的 SHA-256 为 `3df8b62e29292a61cfc8ba0af0dbcb7eba91a19f7e5d26b2a2f59d5eddd419f8`。

## 设备验证

[Android 37 x86_64 模拟器记录](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897) · [测试脚本 add014c](https://github.com/Cheems-gta/Cheems-Launcher/commit/add014c2c8c16a957558da1270577c6a82c719c9)

Fabric API 组从空目录下载游戏，其他组预置了经校验的游戏本体。预置 options.txt 用于跳过首次辅助功能说明。测试通过界面选择加载器和组件，下载后返回主页，重启 Cheems、切到飞行模式，以本地档案检查实际游戏进程和界面。

| 游戏版本 | 选择 | 断网验证进度 | 证据 |
|---|---|---|---|
| 1.21.1 | 原版 | 创建普通世界、进入、保存并退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/job/151505820473) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/artifacts/16731852896) |
| 1.21.1 | Forge 52.1.19 + Cloth Config 15.0.166 | 主菜单、正常退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/job/151505820842) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/artifacts/16732488139) |
| 1.21.1 | Fabric 0.18.6 + Iris、BSL 10.1.9 | 主菜单、正常退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/job/151505820977) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/artifacts/16732636523) |
| 1.21.1 | NeoForge 21.1.268 | 主菜单、正常退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/job/151505821006) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/artifacts/16732092980) |
| 1.21.1 | Quilt 0.29.2 | 主菜单、正常退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/job/151505821039) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/artifacts/16731594233) |
| 1.19.2 | Forge 43.5.2 | 主菜单、正常退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/job/151505821229) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/artifacts/16732981358) |
| 1.21.1 | Fabric 0.19.5 + Fabric API 0.116.5 | 创建普通世界、进入、保存并退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/job/151505821236) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49246550897/artifacts/16733216170) |

七组通过。Fabric API 组通过日志核对了加载器和前置的具体版本。Cloth Config 组确认了实例目录中的 JAR，Forge 主菜单显示 3 个模组。BSL 组确认包文件、Iris 配置及日志中的包名，仅验证到主菜单。

[游戏文件页](docs/cheems-34/install.png) · [加载器版本列表](docs/cheems-34/versions.png) · [选择光影和查看依赖](docs/cheems-34/shader.png)

## 待验证与已知风险

- 尚未在 ARM64 手机验证，不能认定旧版 SIGABRT 已解决。没有完成 30 分钟游玩、保存后重新进入或连续启动 10 次。本轮未测微软登录及多人联机。
- 尚未实测全部构建及组件排列。没有验证 BSL 或 Complementary 的世界渲染。此前的地形缺失、黑屏和 1.21.6 起部分主菜单异常仍需排查。可先选择不添加光影。
