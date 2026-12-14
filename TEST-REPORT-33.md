# Cheems Launcher · cheems.33 · 下载游戏时选择 Mod 加载器

[直接下载 cheems.33 APK](https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-33/Cheems-Launcher-cheems.33.apk) · [GitHub 预发布页与对应源码](https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-33) · [应用源码 c8ea676](https://github.com/Cheems-gta/Cheems-Launcher/commit/c8ea67697e5a216b7a4596ec7c8a57e11dcd895c) · [构建和测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233511085)

在「版本 → 游戏下载」点版本号，在游戏文件页上方选「原版」或一个 Mod 加载器，再点「下载游戏」。已安装的游戏也可以从「游戏下载」进入，选好后点「安装加载器」或「切换到原版」。在「已安装」列表点版本号仍会回到主页，右侧齿轮可管理游戏文件。

- 点选时只预览。客户端下载、资源与加载器文件通过校验后才按游戏版本保存选择。下载失败可重试，直接返回不切换加载器。Forge 系列首次启动还要处理客户端文件。
- 返回首页或重启后使用已保存的实例。原版与各加载器的存档、Mod 和光影目录分开，切回原版保留其他实例。Mod 本身可从「下载中心 → Mod」获取，也可在「本地 Mod」中管理。
- Android 测试包 win.cheems.launcher.autonomous.v33，内部版本 1392。与 cheems.32.1 分开安装，应用私有存档和设置不自动迁移，请保留旧版。[预发布工作流](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49236887459) 上传了同一份开发构建。未登录下载返回 HTTP 200，APK 摘要与测试包一致。
- APK SHA-256 为 `ad17d634607cd582ec68b9201140aef0a0725031e9c65de5fdd5bafa9ae45354`。

## 选择范围

下表列出当前 24 个正式版的下载选项。每个版本还可选原版。横线表示此构建不提供该组合。未列出的历史版本、快照与后续正式版仍未适配。存在下载配置不保证每个 Mod 或游戏运行正常。

| Minecraft | Fabric | Quilt | Forge | NeoForge |
|---|---|---|---|---|
| 1.21.11 | 0.18.4 | 0.28.1 | 61.2.4 | 21.11.48 |
| 1.21.10 | 0.18.4 | 0.28.1 | 60.1.18 | 21.10.64 |
| 1.21.9 | 0.18.4 | 0.28.1 | 59.0.5 | 21.9.16-beta |
| 1.21.8 | 0.18.4 | 0.28.1 | 58.1.26 | 21.8.57 |
| 1.21.7 | 0.18.4 | 0.28.1 | 57.0.3 | 21.7.25-beta |
| 1.21.6 | 0.18.4 | 0.28.1 | 56.0.9 | 21.6.20-beta |
| 1.21.5 | 0.16.14 | 0.28.1 | 55.1.18 | 21.5.101 |
| 1.21.4 | 0.16.14 | 0.28.1 | 54.1.22 | 21.4.161 |
| 1.21.3 | 0.16.14 | 0.28.1 | 53.1.16 | 21.3.100 |
| 1.21.2 | 0.16.14 | 0.28.1 | — | 21.2.1-beta |
| 1.21.1 | 0.16.14 | 0.28.1 | 52.1.20 | 21.1.172 |
| 1.21 | 0.16.14 | 0.28.1 | 51.0.33 | 21.0.167 |
| 1.20.6 | 0.16.14 | 0.28.1 | 50.2.14 | 20.6.144 |
| 1.20.5 | 0.16.14 | 0.28.1 | — | 20.5.21-beta |
| 1.20.4 | 0.16.14 | 0.28.1 | 49.2.13 | 20.4.253 |
| 1.20.3 | 0.16.14 | 0.28.1 | 49.0.2 | 20.3.8-beta |
| 1.20.2 | 0.16.14 | 0.28.1 | 48.1.0 | 20.2.93 |
| 1.20.1 | 0.16.14 | 0.28.1 | 47.4.0 | 47.1.106 |
| 1.20 | 0.16.14 | 0.28.1 | 46.0.14 | — |
| 1.19.4 | 0.16.14 | 0.28.1 | 45.4.0 | — |
| 1.19.3 | 0.16.14 | 0.28.1 | 44.1.0 | — |
| 1.19.2 | 0.16.14 | 0.28.1 | 43.4.0 | — |
| 1.19.1 | 0.16.14 | 0.28.1 | 42.0.9 | — |
| 1.19 | 0.16.14 | 0.28.1 | 41.1.0 | — |

## 构建与文件检查

- 66 项 Flutter 测试、7 组 Java 检查通过。新增用例验证 568 × 320 窗口下每个游戏版本可选的加载器、下载过程中禁止改选、按版本保存、失败重试和切回原版。
- 核对了 24 个 Mojang 版本描述文件的 SHA-1 与版本号。48 个 Fabric 和 Quilt 配置与上游依赖清单一致，71 个不同的加载器及映射 JAR 通过文件大小和 SHA-256 校验。[检查脚本 c0b56ef](https://github.com/Cheems-gta/Cheems-Launcher/blob/c0b56ef/audit/check-loader-profiles.py) 修正了检查工具对较新 Fabric 版本和依赖数量的旧假设，该提交不影响 APK。
- 40 个 Forge 系列安装器通过大小、SHA-256 和 ZIP 校验。配置引用的 681 个不同文件路径通过静态一致性检查。与 [cheems.32.1](TEST-REPORT-32.md) 的安装清单相同，本轮未重新逐一下载这 681 个文件。
- GitHub 构建包摘要、APK 摘要和源码归档提交号已核对。签名、Cheems 山形图标、独立游戏进程和堆指针标记兼容设置通过检查。DEX 中 Cheems 运行类 37 个，HMCL 类 6 个，com/tungsten/fcl 与 com/mio 类均为 0。检查 APK 和 arm64-v8a、x86_64 两份各 284 项的运行包未检出已知 FCL 标识。其他上游开源运行库及对应许可继续保留。

## Android 37 测试

[Android 测试提交 7556286](https://github.com/Cheems-gta/Cheems-Launcher/commit/75562861e1d90d453224a4d3647434e568c384a1) · [分组记录与截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126)

测试在 x86_64 模拟器上运行。为便于定位菜单，预设了跳过首次辅助功能说明的 options.txt。1.21.1 Quilt 和 1.19.2 Forge 预装了校验过的游戏本体，在已安装版本上添加加载器。其余四组从应用内下载游戏。测试脚本在下载后返回首页，强制结束并重开 Cheems，再开启飞行模式，以本地档案启动，检查独立实例下的游戏日志。

六组均通过。返回首页与重新启动后显示的选择一致。日志使用了对应的实例目录，截图可核对游戏主菜单版本标识。原版及 Fabric 另有玩家加入、全部维度已保存、非试玩世界 level.dat 存在和退出游戏的记录。

| 游戏 | 选择 | 断网验证范围 | 证据 |
|---|---|---|---|
| 1.21.1 | NeoForge 21.1.172 | 主菜单、正常退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126/job/151463222863) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126/artifacts/16726303000) |
| 1.21.1 | Forge 52.1.20 | 主菜单、正常退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126/job/151463222979) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126/artifacts/16726482330) |
| 1.21.1 | 原版 | 进入普通世界、保存、正常退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126/job/151463223055) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126/artifacts/16727535185) |
| 1.21.1 | Fabric 0.16.14 | 进入普通世界、保存、正常退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126/job/151463223057) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126/artifacts/16727560495) |
| 1.19.2 | Forge 43.4.0 | 主菜单、正常退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126/job/151463223096) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126/artifacts/16725219669) |
| 1.21.1 | Quilt 0.28.1 | 主菜单、正常退出 | [日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126/job/151463223217) · [截图](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49233649126/artifacts/16727085553) |

## 待验证

- 尚未在 ARM64 真机复测原生 SIGABRT，也未做 30 分钟游玩、同一世界重进或连续启动 10 次的验收。微软登录和多人游戏沿用旧实现，本轮未实测。
- 此次覆盖 24 个版本的选择界面，未实际启动全部 88 种加载器组合。1.21.6 至 1.21.11 的图形兼容风险以及部分光影地形缺失仍保留在待解决清单。此次未修改渲染器，未复测第三方 Mod 和光影。
