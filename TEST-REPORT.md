# Cheems Launcher · cheems.25.1 独立运行层验收记录

独立分支 [runtime-autonomy](https://github.com/Cheems-gta/Cheems-Launcher/tree/runtime-autonomy) 的开发签名测试包。没有替换默认分支或 cheems.24。未连接 ARM64 手机。

## 源码与构建

| 步骤 | 提交及结果 |
| --- | --- |
| 基线与参照 | .24 [3c39a79](https://github.com/Cheems-gta/Cheems-Launcher/commit/3c39a7942eedaa6c1bfb0694c96f5a0a578ea206)，.23 [1899b8e](https://github.com/Cheems-gta/Cheems-Launcher/commit/1899b8e6b4547cc192b7173d6d4ccccc44d05cc1) |
| 首次独立集成 | 83f04af 引入上游 HMCLCore 参数子集，272ff85 增加 Java 运行包暂存与恢复，4e2ca88 接入 Flutter 协议和多个离线档案。合并到 6140db1 后[构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48955321613)通过，47 项 Flutter 测试和 6 组 Java 检查通过。初次[界面测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48955478523)未定位到输入框，改为优先匹配可点击节点。 |
| 实例隔离 | 04ee2a4 [构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48955937559)通过，加入 Fabric 0.16.14 独立目录、依赖校验和 KnotClient 入口。[第二轮模拟器](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48956106265)完成档案创建，点击启动后在游戏进程创建前失败。 |
| 解除旧通道 | 36aa453 [构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48956308303)通过，将旧通道、组件页面和相应旧测试移出 Flutter 工程，增加下载中心回归。1868312 加入 DEX 及 ELF 审计脚本。 |
| Android 参数解析 | [2a84a1e](https://github.com/Cheems-gta/Cheems-Launcher/commit/2a84a1eba429caf06e1cd95acd26d699c557e669) 修正占位符正则中未转义的右花括号，增加分阶段错误信息。ICU 76 在修复前返回 U_REGEX_RULE_SYNTAX，修复后返回 U_ZERO_ERROR。[构建及签名核验](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48956999406)通过。 |
| 菜单触摸 | 2a84a1e [模拟器回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48957025372)已渲染三个原版及 Fabric 主菜单，注入崩溃诊断通过。菜单点击后未进世界或正常退出。[142cf50](https://github.com/Cheems-gta/Cheems-Launcher/commit/142cf501ad3df83ee0b51080b13837d988bd64b9) 调整位置回调顺序及光标捕获切换时的松开事件。[重新构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48958056301)通过。 |
| 输入和焦点 | 142cf50 [模拟器回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48958088579)仍未正常点击菜单。[24c772a 构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48959085310)补充首次焦点、光标进入和状态记录。[日志](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48959111062)证实触摸抵达轮询线程且有点击和移动回调，但仍未正常退出。 |
| 窗口尺寸 | [0bdfe47](https://github.com/Cheems-gta/Cheems-Launcher/commit/0bdfe47f05d489dc6ff0fb06ce59f18e7fa50c9a) 将 Android 实际渲染尺寸同步到游戏参数和 GLFW 窗口、帧缓冲回调。[构建记录](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48960069658) |
| 离线单人和本地 Mod | [12114bb](https://github.com/Cheems-gta/Cheems-Launcher/commit/12114bb0b74704b3806aaea5458ec7ac83573a3c) 分开本地昵称与试玩，新增 Fabric 准备、断网导入入口及启动前身份复核。[构建和检查通过](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48991972380) |

## 候选 APK

- 构建提交为 `12114bb0b74704b3806aaea5458ec7ac83573a3c`，APK 的 SHA-256 为 `c1fe8ea80b4d5dfa1e2cc65994718875f2029b26926074bb538cc03e4afd5fab`。
- Android 8 及以上，arm64-v8a 和 x86_64。版本 1.3.5.0-cheems.25.1，包名 win.cheems.launcher.autonomous。与 .24 分包安装，不共享私有存档和授权。和 .25（0bdfe47）同包名但开发签名不同，不能直接覆盖。请保留旧应用，卸载或清除数据会丢失应用私有存档。
- 构建任务保留匹配该 APK 的源码归档和许可证。使用 [README](README.md) 中的构建步骤，固定来源及校验值见 host 和 runtime。使用了上游 HMCL 的参数解析及规则子集，保留其作者、GPL 和附加条款。Java、LWJGL、GLFW、JNA、MobileGlues、OpenAL 等仍是第三方组件。

## 剩余 FCL 依赖清单

| 检查项 | .24 ARM64 基线 | .25.1 双架构候选 |
| --- | --- | --- |
| DEX 类定义中 com/tungsten/fcl 前缀 | 4922 | 0 |
| DEX 类定义中 com/mio/ 前缀 | 599 | 0 |
| 旧 app_runtime 资源路径 | 72 | 0 |
| org/jackhuang/hmcl/ 前缀 | 1 | 6 |
| win/cheems/independent/ 前缀 | 6 | 25 |

- 独立构建不调用 stability/prepare.sh，不下载 FCL 基础包。DEX、Flutter 编译产物、资源与两个嵌套运行包均未检出扫描清单中的 FCL 标记，同时核对了 Cheems 类、JNI 入口、GLFW 适配符号及 HMCL 参数类。两个运行包分别为 277 项，包内校验和与本地复检相符。未声明所有第三方代码均为自研。
- 仓库保留 stability、stability/legacy-ui 和旧工作流作为对照，复现旧版请使用原分支。当前编辑器保留 FCL 格式的按键 JSON 解析与样式字段，不调用其运行组件。类名前缀统计无法识别所有混淆代码，审计范围以脚本为准。
- 可在仓库根目录运行 `python3 host/verify-apk.py APK路径`、`python3 audit/dex-inventory.py 基线APK路径 候选APK路径` 和 `python3 audit/elf-alignment.py 候选APK路径`。

## 实现和使用范围

- 首页保留草原背景、侧栏及按键编辑入口。首次协议和隐私政策使用 Flutter。Cheems 负责版本清单校验、依赖、账号、实例、JVM 准备、进程交接、触控、崩溃报告。Android 通过同 UID 的一次性 Binder 将参数交给独立的 `:game` 进程。按架构校验并解压 Java 21，使用 JNI_CreateJavaVM、SurfaceView、EGL、GLFW 3.4 窗口适配及 LWJGL 3.3.3。
- 初次联网用本应用的微软设备码登录验证 Java 版，下载 1.21.1 文件。首页「离线登录」选择正版档案或创建本地昵称，首页应显示「正版离线 · 完整单人」。昵称沿用已验证账号的 UUID，同一世界的玩家背包不会随昵称分开。切换离线时不点「退出账号」，退出会清除缓存授权。
- 没有本版授权缓存时可以先保存昵称，不自动跳转微软或试玩。只有单独点击「官方试玩」才启用试玩，试玩选择仅在当前会话有效。两种离线模式关闭多人及聊天。在线模式保留微软登录与多人参数。
- 首次联网在首页「本地 Mod」点「准备并启用 Fabric」。缓存校验通过后可断网导入适配 1.21.1 Fabric 的 JAR，使用「管理 Mod」卸载。原版与 Fabric 分别使用 `instances/1.21.1` 和 `instances/1.21.1-fabric`，各自保存世界。

## 回归

- 54 项 Flutter 测试通过，含小屏协议滚动、昵称重选、同名档案隔离、安装校验、下载中心、按键与微软授权模拟。Java 6 组检查通过，覆盖参数、运行包、Mod 库、堆上限、日志和原生栈。ICU 正则检查通过。三份官方版本清单经 SHA-1 校验后，用测试身份核对试玩、授权离线及在线参数。可运行 `python3 audit/check-official-templates.py` 重做参数检查。
- 主机测试 `bash audit/control-check.sh` 通过。与 GLFW 3.4 的 input.c 和 null_window.c 一同编译，用回调检查丢弃首次移动后的位置、重复点击、缩放、光标捕获和松开。
- 上一版 .25（0bdfe47）的 [Android 回归脚本 da6dfe6](https://github.com/Cheems-gta/Cheems-Launcher/tree/da6dfe60f5574b844c98588ab0632317683aeae7/host)及[对应运行](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48960084875)。在 Android API 37 x86_64 模拟器中使用官方试玩，模拟器预放已校验的 Mojang 文件并跳过游戏内辅助功能向导。未预设授权或替代游戏客户端。该版 1.21.1 连续启动 10 次和试玩世界两次存取通过，1.21.4 退出按钮坐标与其他版本不一致，旧脚本该项失败。新版测试按实际位置点击。
- 本版 .25.1 的 [Android 回归脚本 ca28aeb](https://github.com/Cheems-gta/Cheems-Launcher/tree/ca28aeb69ffe6002c2ddce2e724f4b24a40222be/host)及[运行证据](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48992110827)使用同一份已验 SHA-256 的 APK。测试环境为 Android API 37、x86_64、4 KiB 页、1280×720。使用官方试玩，预放已校验的客户端和资源，未验证首次完整下载。没有导入正版凭据。

| 本版 Android 测试 | 结果与证据范围 |
| --- | --- |
| 1.20.6、1.21.4 | 均渲染主菜单并正常退出，Cheems 主进程保留。 |
| 故障隔离 | 仅向临时模拟器的游戏进程注入 SIGABRT，主进程保留，报告显示状态 6、堆上限、Android API、崩溃线程和信号。不能由此判断原手机的崩溃原因。 |
| 断网文件选择 | 在飞行模式下从 Android 文件选择器导入仅含清单的测试 JAR，核对实例文件和管理列表。 |
| Fabric 0.16.14 | 预置测试 JAR，联网准备 Fabric 后断网，加载器发现 cheems_smoke 1.0.0，返回启动器后可卸载。 |
| 1.21.1 原版断网存取 | 「离线登录」弹窗只允许未验证用户保存档案。关闭弹窗并明确选择「官方试玩」后创建、保存、重进同一试玩世界并再次保存。两轮均有 joined the game、All dimensions are saved、level.dat 和正常返回主进程的证据。脚本触发移动、视角滑动、虚拟暂停及保存退出。 |
| 1.21.1 连续启动 | 试玩模式 10/10。每轮单独检查游戏进程、当轮纹理加载日志和停止记录，返回首页时确认原主进程仍在且没有诊断弹窗。该项只到主菜单，没有连续进入世界十次。 |
| 正式 Fabric API | [测试脚本 0453aa3](https://github.com/Cheems-gta/Cheems-Launcher/tree/0453aa374ba9fdfd8d0b4d738485ca34c9c11009/host)和[独立运行](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48993322470)使用相同 APK。在首页准备 Fabric 后切飞行模式，用系统文件选择器导入 Fabric API 0.116.5+1.21.1，复核 SHA-256，游戏日志确认 Indigo 注册。进入试玩世界并保存，正常返回，操作管理界面卸载并核对文件消失。 |

### 证据索引

- 证据压缩包中的 `android/world/owned-entry.png` 是未验证时的完整单人入口。该脚本随后取消并主动选了官方试玩，后续游戏截图显示 Demo。没有已验证账号的实机截图。
- `android/fabric-api/` 是正式模组的导入、游戏、保存、卸载截图。`android/repeat/` 是连续 10 轮主菜单和退出截图。`android/crash/report.png` 来自故障注入。`ci/` 保留相关日志摘录及完整任务链接。
- 应用及源代码可从[本次构建产物](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/48991972380/artifacts/16624248205)获取。测试脚本位于上表所列独立分支提交，未编入 APK。

## 待验证与已知限制

- 未使用真实微软账号。真实授权、完整离线单人创建和重进世界、正版离线带模组游玩、在线多人均待验证。模拟授权与参数检查不能替代这些测试。
- 未连接 ARM64 实机，未完成 30 分钟实际游玩或 ARM64 连续启动十次。未复现原手机异常，不能宣称状态 6 已修复。模拟器只覆盖基础触摸、视角和暂停，所有按键、多指及不同屏幕比例待测。1280×720 默认布局的部分按键会和游戏提示、状态栏重叠。
- 当前 Surface 销毁时请求关闭游戏，未实现热重绑。38 个 ARM64 原生库（含 libjvm.so）的最小 PT_LOAD 对齐为 4096 字节，16 KiB 页设备兼容性待查。
- 本版支持范围限 Java 21 的 1.20.6、1.21.1、1.21.4 原版及 1.21.1 Fabric 0.16.14。Java 8、17、25 和 .24 的其他渲染器尚未迁移。Forge、NeoForge、Quilt 及对应的 ProjectE 不能在此 Fabric 实例运行。未验证其他第三方模组或整合包。
