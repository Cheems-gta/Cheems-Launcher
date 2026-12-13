# Cheems Launcher · cheems.32.1

[下载开发包及对应源码](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112457049/artifacts/16674799834) · [应用提交 290f1c8b103da9a15f426d498b817806004f8554](https://github.com/Cheems-gta/Cheems-Launcher/commit/290f1c8b103da9a15f426d498b817806004f8554) · [构建检查](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112457049) · [Android 回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112541031)

包名为 win.cheems.launcher.autonomous.v32，内部版本 1391，采用 Android 开发证书，安装后与 .30、.31.1 并存。不同包之间的用户数据、存档、按键与模组不自动迁移。请保留原应用和存档。未发布正式 Release。

APK SHA-256 为 `8d074283f5b1cbc5f5fd02f621c11c8f16d03c8828f07e7abe128a734279d974`。已核对 GitHub 归档摘要、APK 摘要及源码归档对应的提交。

## 使用与范围

- 主页点「切换加载器」，或从「本地 Mod」选择实例并准备依赖。首次准备需要联网。切回「原版 · 不加载 Mod 和光影」时不删除其他实例的文件，各自使用独立存档。
- 「本地 Mod → 管理 Mod」可导入、停用、启用和卸载。停用只在文件名末尾增加 .disabled。等价交换 ProjectE 的三个目标为 1.19.2 Forge 43.4.0、1.20.1 Forge 47.4.0、1.21.1 NeoForge 21.1.172。
- 「下载中心 → 光影 → 管理光影」可按实例安装光影模组及依赖，选择 ZIP、关闭或删除光影。OptiFine 只提供 Forge 兼容 JAR 的手动导入、冲突检查和配置管理，不分发 OptiFine。实际 OptiFine 版本、机型兼容性待测。
- 游戏画面底部直接点按或横滑九格。菜单与背包释放触摸区域。经典布局保留左下摇杆，疾跑按住生效，松开释放 Ctrl。仍可在设置里重置布局。

| Mod 加载器 | 启动配置覆盖 | 光影安装清单 |
| --- | --- | --- |
| Fabric | 24 个版本。1.21.6 起使用 0.18.4，其余为 0.16.14 | 24 组 Iris |
| Quilt | 24 个版本，0.28.1 | 24 组 Iris，部分使用 Fabric 兼容组件 |
| Forge | 22 个版本，不含 1.20.5 和 1.21.2 | 6 组 Oculus，可另行手动导入兼容的 OptiFine |
| NeoForge | 18 个版本，1.20.1 起，部分为测试版 | 10 组 Iris，1.20.1 为 Oculus |

覆盖范围按 [启动配置](cheems_ui/lib/catalog.dart)、[上游安装器](runtime/installers.json) 和 [光影清单](cheems_ui/assets/forge/shaders.json) 统计。版本列表为 1.19 到 1.21.11 的 24 个正式版。未提供启动配置的旧版加载器仅保留目录检索和文件库功能。各配置尚未全部进入世界验证。

## 构建及回归过程

1. [cheems.31 与 31.1](TEST-REPORT-31.md) 接入三组 ProjectE 和九格触控。随后在 [f55cf26 的首轮检查](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49111087399) 发现旧断言仍要求拒绝 1.21.1 Forge。保留对未支持组合的拒绝检查，同时增加同版本 Forge、NeoForge 目录隔离断言。
2. [cheems.32 d26fec6](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49111261892) 通过构建。[第一轮 Android 验证 558b0a8](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49111304458) 中，1.21.1 Forge 52.1.20 实际进入世界，三种 ProjectE 组合成功保存退出。Iris 与 Oculus 载入测试 ZIP，画面有色调变化但地形缺失。1.21.6 至 1.21.10 进程正常退出，截图仍缺少菜单按钮。离线重进脚本在检查进程时失败，截图显示游戏仍在加载。
3. cheems.32.1 修正 Quilt 1.21.1 的 Sodium 版本，适配 Iris 1.8.8 声明的 0.6.x。Mesa 创建桌面 OpenGL 核心上下文失败时会重试兼容上下文，并读取实际版本。增加模组依赖错误和光影编译错误的诊断。测试代码 [ad2a221c8566df130eed5dc83dcae4ff91acb7e1](https://github.com/Cheems-gta/Cheems-Launcher/commit/ad2a221c8566df130eed5dc83dcae4ff91acb7e1) 复核进程存活、九格选中框及光影最后一遍绘制的颜色。
4. 63 项 Flutter 测试和 7 组 Java 检查通过。逐项核对 40 份 Forge 系列清单的 681 个不同文件的大小和摘要。65 组光影安装清单引用 80 个不同 JAR，已核对 SHA-512 和 ZIP 完整性。导入 OptiFine 及冲突回滚采用测试文件。
5. 签名 APK 的 1047 个 DEX 类定义与两套各 284 项运行归档中，未发现脚本列出的 FCL 运行模块标记。双架构均含 Cheems 的快捷栏、触摸、JVM 启动接口及 40 份对应的启动配置。保留 HMCL 的 6 个类、旧按键 JSON 导入、仓库对照源码及 [第三方开源组件和许可](README.md#许可)。静态扫描无法证明全部源码来源。

## Android 37 回归

GitHub Actions 的 x86_64 模拟器，4096 字节内存页。预置已校验的客户端文件，应用内创建本地档案，启动前开启飞行模式。加载器由应用准备。ProjectE 测试使用从上游下载并核对 SHA-256 的预置 JAR，未覆盖在下载中心点击下载的完整路径。光影测试使用自行编写的小型测试包。原版版本检查仅覆盖菜单及退出，另列进入世界的组合。

| 测试任务 | 观察结果 |
| --- | --- |
| [触屏与键盘](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112541031/job/151075440764) | 世界中选中框依次落在第 5、9、1 格。中文按钮依旧为原布局，背包、按住和释放疾跑均有截图。 |
| [Forge 47](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112541031/job/151075440927) | 1.20.1 Forge 47.4.0 检出 ProjectE、进入世界、保存退出。 |
| [Fabric](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112541031/job/151075440944) | 1.21.1 Fabric 0.16.14，文件选择器导入 Fabric API，停用、恢复原 JAR、进入世界并保存。 |
| [Forge 43](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112541031/job/151075441018) | 1.19.2 Forge 43.4.0 检出 ProjectE、进入世界、保存退出。 |
| [Iris](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112541031/job/151075441027) | 1.21.1 Fabric 与 Iris 1.8.8。测试光影最后一遍绘制的两处采样符合预期，地形缺失。 |
| [离线重进](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112541031/job/151075441031) | 原版 1.21.1 本地玩家创建世界、保存、退出。应用重启后重进同一世界并再次保存。 |
| [Quilt](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112541031/job/151075441069) | 1.21.1 Quilt 0.28.1 进入世界并保存。未实测所有 Quilt 光影组合。 |
| [Oculus](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112541031/job/151075441071) | 1.20.1 Forge 与 Oculus 1.8.0。测试光影最后一遍绘制的两处采样符合预期，地形缺失。 |
| [NeoForge](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112541031/job/151075441073) | 1.21.1 NeoForge 21.1.172 检出 ProjectE、进入世界、保存退出。 |
| [Forge 52](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49112541031/job/151075441078) | 1.21.1 Forge 52.1.20 进入世界并保存。 |

Iris、Oculus 的光影启用、关闭、重选、进入世界和保存均成功。实际截图中出现测试光影指定的洋红与青色标记，两个采样点均为 (255, 0, 255) 和 (0, 255, 255)，但地形不可见。该测试只断言最后一遍绘制，没有检测地形质量。两个组合均未通过画面验收。

[独立测试 b957a54](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49114437753/job/151081383595) 在 1.21.1 Fabric 安装 Iris，启用、关闭、再启用测试光影，断网点击「原版 · 不加载 Mod 和光影」后进入普通世界，保存并退出。原版目录没有 Mod JAR，启动日志没有加载器和光影记录。Fabric 的 Iris 文件和启用设置均保留。

### 主菜单画面

- 1.19、1.19.1 至 1.19.4，1.20、1.20.1 至 1.20.6，1.21、1.21.1 至 1.21.5 共 18 个版本在默认模拟器上显示完整主菜单且可以退出。只对上表列出的组合做了进一步的世界验证。
- 1.21.6 至 1.21.10 共 5 个版本有大块黑色区域，主菜单按钮不可见，未通过画面验收。日志记录创建桌面 OpenGL 核心与兼容上下文时返回 EGL_BAD_MATCH (0x3009)，Zink 初始化失败并回退。CI 只检测到退出流程完成，截图复核优先。
- [1.21.11 限时复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49114437753/job/151081383378) 日志已出现玩家和资源创建记录，随后 ADB 查询进程及截屏超时。两张失效截图都是空文件。没有主菜单画面、有效崩溃栈或正常退出证据。该版本未通过，主回归中同版本任务亦未及时返回。
- [替换模拟器图形后端的对照组](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49113831847) 使用同一 APK 和 swangle。四组在等待启动器 Activity 时均返回 255，没有取得游戏画面，无法据此判定游戏兼容性。

### 未验证项目

- 原 ARM64 手机上出现的 SIGABRT、16 KiB 页设备、触屏组合操作手感、30 分钟实际游玩和本版连续启动 10 次。延用应用级的堆指针标签兼容开关，降低了部分系统内存错误检测能力。没有定位截断指针的指令。
- 未更改微软登录。真人账号登录、多人联网、Realms 及各版本的全部模组依赖组合均未作通过判定。下载中心 ProjectE 的搜索、显示及文件名匹配有 Flutter 测试，完整点击下载路径待验证。
