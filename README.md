# Cheems Launcher · Android 运行层稳定性分支

本分支从侧栏版 cheems.23（1899b8e）分出。当前构建入口为 [.github/workflows/stability.yml](.github/workflows/stability.yml)。原独立运行层和测试仍保留在 host、runtime 和 sidebar.yml 中，供逐项回归对照。

## 对应源码与构建

1. 获取 [0c35538 的源码归档](https://github.com/Cheems-gta/Cheems-Launcher/blob/0c355388a69df01cac6dccb95d2a41f5f8ccbcda/Cheems-FCL-base-source-cheems.17.tar.gz)，Git LFS 用户需取回实际文件。SHA-256 为 ebea9fd13aef81231be360608ce4c9b5b298be5f10fb47a603891b8f8a548892。
2. 在本分支根目录运行 `bash stability/prepare.sh /path/to/Cheems-FCL-base-source-cheems.17.tar.gz /tmp/cheems-src`，目标目录应尚未创建。脚本验证归档、合入原 cheems.18 补丁及本分支改动，复制 Cheems 公共界面代码、资源、进程交接和诊断实现。
3. 在生成目录按工作流运行 Flutter 模块构建和 Gradle。使用 JDK 17、Flutter 3.50.1、SDK 36、NDK 27.0.12077973、CMake 3.22.1。设备码注册使用 Cheems 公共客户端 ID。测试构建沿用 cheems.18 的调试包名和开发证书。共享实例默认位于 Cheems/.minecraft，需同意原有协议并授予文件管理权限。cheems.23 的独立私有数据目录不自动迁移。

完整源代码由上述固定归档和同一提交的源码包共同组成。保留上游 [Fold Craft Launcher](https://github.com/FCL-Team/FoldCraftLauncher)、[HMCL](https://github.com/HMCL-dev/HMCL) 和 Amethyst 等原作者的版权声明。GPL-3.0 条款见 [LICENSE](LICENSE)，组件来源及各自条款见生成目录的 README.md 和各模块许可证。游戏本体由用户授权后从官方来源下载。

## 启动路径与排查

| 部分 | cheems.23 | 本分支 |
| --- | --- | --- |
| 入口与授权 | Flutter 设备码及所有权校验，独立原版参数 | 共用设备码及所有权校验，单次同 UID Binder 交接，HMCL 衍生的 MicrosoftSession、AuthInfo、DefaultLauncher 组装会话和参数 |
| 版本和依赖 | 原版白名单和便携 Java 库 | FCLGameRepository、LauncherHelper、LibFilter、组件安装与实例 Mod 目录，按实例隔离运行目录 |
| Java 和内存 | JNI_CreateJavaVM、Java 21、512–1536 MiB | JavaManager 按版本元数据选 8、17、21、25，16 回退到 17，Cleanroom 按版本选 21 或 25。JLI_Launch 使用仓库计算的堆上限，默认初始堆至多 512 MiB |
| 窗口与输入 | 自建 GLFW Null、SurfaceView | FCLBridge、LWJGL 3.3.3/3.4.1、GLFW 回调，TextureView 重建同步缓冲区尺寸和触控。使用 Cheems 手柄布局和游戏内编辑 |
| 图形 | 固定 MobileGlues | 按实例选择 EGL 和 OpenGL 库，默认 Krypton Wrapper。26.1 使用全局默认设置时选 MobileGlues，保留实例指定值及 SFPEW，每版本低分辨率可选 |
| 原生库 | 独立运行包 | 按 ABI 提取 JRE、JNA、LWJGL。ARM64 JRE 8 的 libjvm.so 载入段对齐 64 KiB，17、21、25 为 4 KiB。16 KiB 页兼容模式仍待真机验证 |
| 进程与故障 | 独立游戏进程，记录阶段和 Android 退出信息 | 保留 :game 隔离。启动准备、JVM 窗口与游戏服务共用进程，避免跨进程丢失静态桥。保留系统 SIGABRT 处理，主页按启动时间读取退出信息、崩溃线程及日志分类 |

## 实机验收与替换条件

优先 1.21.1 原版。分别记录账号授权、已验证离线单人、主菜单、新建并进入世界、移动及触屏、连续游玩 30 分钟、保存后重进和连续 10 次正常启动。无已验证账号的官方试玩仅供检查启动路径。每项记录具体构建、设备 ABI、系统、页大小及证据。实机验收前保持成熟运行层为默认。后续每次仅替换一个模块，以同一实例重跑验收。失败时仅撤销该模块的提交并复测。
