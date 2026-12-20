# Cheems 39.12 测试记录

[应用源码 81bd0a3](https://github.com/Cheems-gta/Cheems-Launcher/commit/81bd0a3b182700bdf3eee9dcf1db07b9d76b0198) · [构建及 Flutter 测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50607336204) · [签名包安装检查 6b1c6e9](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50608229035)

APK SHA-256 为 `46d548dfdc8e508eaadbda2fad7ee5f8537c01ed4542c0f9e6a1e381cc0fdadf`。106 项 Flutter 测试通过。Android 37 模拟器全新安装、从 39.11 覆盖安装、文件选择器导入、重复与冲突检查通过。

## [104 个正式版组件清单](Cheems-39.12-shaders.csv)

[933 个版本页面检查 c8be92f](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50607375469)覆盖页面与组件选择。81 个正式版提供 Mod 加载器，共 167 个组合。74 个正式版在选择相应加载器后有预设光影包。33 个正式版支持自动安装光影引擎，12 个可导入 OptiFine，两组重合 11 个。余下 70 个尚未接入光影引擎。保存 ZIP 只代表文件下载成功。

## [Android 37 x86_64 模拟器检查 af9bff9](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50608231313)

- 新增 1.13、1.13.1、1.11.1、1.10.1、1.9.1、1.9.2、1.9.3 的 Ornithe Gen 1 配置。七组使用 0.16.14，均有初始化记录并看到主菜单。
- 1.13 Ornithe 和 1.12.2 Forge 从版本页下载 BSL 并核对 SHA-512。1.13 系列尚无可直接启用的引擎。
- 1.12.2 Forge 14.23.5.2860 配合 OptiFine G5 到主菜单。日志检测到 OptiFine，未确认 BSL 生效。官网列出的配套 Forge 为 2847。F5 未做 Android 运行测试。
- 未验证 ARM64 手机渲染、进世界启用光影、30 分钟游玩、保存重进及 10 次连续启动。退出状态 255 缺少对应的 Java 异常，本次未判定原因。

## 兼容性对照

HMCL 的[组件版本列表](https://github.com/HMCL-dev/HMCL/blob/c5d204bb10c29da0a1f90621b559ebf9cf3207d0/HMCLCore/src/main/java/org/jackhuang/hmcl/download/DownloadProvider.java#L56)和 [Java 版本约束](https://github.com/HMCL-dev/HMCL/blob/c5d204bb10c29da0a1f90621b559ebf9cf3207d0/HMCLCore/src/main/java/org/jackhuang/hmcl/game/JavaVersionConstraint.java#L62)分开处理。Cheems 当前按预设配置提供加载器，1.12.2 仍用 Java 21 兼容模式。老 Forge 与 Java 8 的对照测试尚待完成。
