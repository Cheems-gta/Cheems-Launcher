# 当前进度
v0.1.0：Flutter UI、官方目录适配器、Rust 独立解析模块、两组单元测试及 Android CI 源码。
2026-11-28：初始化 GitHub 仓库，准备提交源码。当前环境没有 Flutter/Rust SDK，尚无实际构建或设备测试结果。

v0.1.1：新增移动端虚拟按键编辑器、任意文字标签与文本动作、拖动、缩放、增删及本地保存；增加布局序列化测试。源码已准备提交，CI/实机结果尚未确认。

v0.1.2：加入版本详情、Java 要求、官方客户端 JAR 下载、进度、重复下载校验及失败清理。增加 mock HTTP 测试。现有接口未返回可核验的 CI 结果；本轮未执行 Flutter/Rust 测试或实机测试。

CI 修复：运行 46132043170 的 Rust 测试成功；Android 在 Flutter 3.50.1 静态分析阶段因三个 material.dart 弃用 info 退出，未执行测试及 APK 构建。调整 flutter analyze --no-fatal-infos，保留 warning/error 阻断；新版构建结果待确认。

上一版 CI 46132621187：已查询到 core 与 android-preview 均 success。用户确认新版方向。
v0.1.3：增加 Android 游戏数据批量下载、资源索引、依赖规则、SHA-1/大小校验、文件复用与进度；移动端横屏及侧栏布局；增加 mock 安装测试。新版本 CI 和实机测试尚未完成。

v0.1.4：用户反馈 v0.1.3 无明显区别；查到已知成功构建 46132621187 的工件实际 SHA 为 a1a76cb（v0.1.2），未确认用户下载的是哪个构建。新版首页改为双栏游戏安装中心、显式构建版本；CI 使用版本+提交号命名并校验打包后的版本和横屏 manifest。新构建结果尚未确认。

v0.1.5：用户反馈横屏空间不足和缺少开始游戏按钮。新增紧凑侧栏、首页及详情页固定底部操作区、版本选择持久化、离线游戏数据 SHA-1 检查和真实运行条件诊断。开始游戏按钮仅进入预检，尚不执行 JVM。新增预检单元测试；本轮 CI/实机结果未确认。

v0.1.6-runtime 实验分支：固定 Amethyst 上游提交；Flutter AAR 内嵌原生宿主、固定 Java JAR 执行桥、源码构建 CI。未运行 CI/设备测试，未发布 APK。源码审查发现上游登录标识及凭据日志风险，实验不暴露原启动界面，不提供账号登录。main 保留用户认可的 v0.1.5。

本地宿主验证：javac --release 8、jar cfe、java -jar 固定探针通过，输出 CHEEMS_JVM_OK / Java 21.0.12.1 / amd64；仅证明测试 JAR 可执行，不是 Android JVM。当前环境缺 Flutter/Gradle，完整 Android 构建与真机执行未验证。

运行层 CI 46136110550：Java 探针、Flutter AAR、上游源码、移动 JRE8 下载、宿主准备均通过；最终构建因 MioLibPatcher 需要宿主 JDK8 而失败。普通 CI 46136110440 的 Rust/Flutter 测试通过，Android 构建因 Maven Central 429 失败。安装宿主 JDK8/17/21，明确工具链发现并开启 stacktrace；实验分支不再自动运行普通 APK 工作流。新结果待确认。

CI 46137227653 的 embedded-runtime 任务全部通过，包括最终原生 APK 构建。尚无设备 JVM 执行验证。下一阶段新增 API34 x86_64 模拟器安装、固定探针触发、沙箱标记/Java8/架构检查，失败自动输出日志；实验 APK 不上传。新模拟器任务未运行验证。

CI 46138288437：原生 APK 再次构建成功（BUILD SUCCESSFUL，90 tasks）；KVM 检查退出 1，Android 模拟器测试被跳过，不能判断 JVM 执行是否成功。将 KVM 变为能力检测，缺失或不可访问时通过模拟器 action 的 disable-linux-hw-accel 启用软件模拟；延长启动和固定探针等待时间，仍要求真实 Java8/x86_64 沙箱标记。新一轮结果待确认。

CI 46138972495：APK 构建、软件模拟回退及安装成功；原生 JavaGUILauncherActivity 已出现在前台，但在限时内未产生预期 Java8/x86_64 标记。旧诊断只保留尾部系统日志，无法确认 JVM 失败的具体位置。修订：固定探针在原生进程显式选择 JRE8、仅该探针跳过 AWT 初始化及自定义 JVM 参数，保留 logcat 并记录 native JVM 阶段、应用私有结果及上游 latestlog/crash。新 CI 待验证，不声称已修复根因。

46141380527 的 Android 测试在 getRuntimeHome("Internal") 抛出 Selected runtime is broken。固定上游在每个进程启动时异步安装 JRE，而 release 先于安装完成标记出现。本次改为启动器进程独占安装，postPrepare 完成后才发布版本标记，探针等待完整版本匹配。已对固定 SHA 实际执行 prepare_host.py（本地使用测试 POM 和占位 JAR 验证源码转换），bash -n runtime/emulator_smoke.sh 和 git diff --check 通过。Android 执行待 CI。

CI 46143609918 (c43fff30) 实际输出 CHEEMS_JVM_OK / Java 1.8.0_482-internal / amd64，确认 Android API34 x86_64 模拟器内 JVM 执行成功。本轮扩展 Java21：固定上游 release 的 ARM64/x86_64 归档 SHA-256，独立安装到 Cheems21，检查 APK 中两个 ABI 和归档哈希，CI 分别从干净应用数据执行 Java8/21 固定探针。新代码尚未完成 CI 验证；静态 ABI 检查不能替代 ARM64 真机。

CI 46147379879 (fe04b0f) 全部通过：Android x86_64 实际执行 Java 1.8.0_482-internal 与 21.0.1-internal；APK ARM64 31 个库、x86_64 28 个库，Java21 双 ABI SHA256 校验通过。本轮新增 Java17 固定上游 SHA256 归档、复用现代 JRE 安装流程、Java8/17/21 各自 class-file target 的固定探针及 CI 回归。新改动尚未执行 CI；ARM64 真机未验证。

CI 46149732438 (fd92f43) 成功，Android x86_64 实际执行对应字节码目标 Java8/17/21，版本分别 1.8.0_482、17.0.19、21.0.1；双 ABI APK 归档 SHA256 检查通过。ARM64 真机仍未验证。按用户要求开始第三阶段：新增独立非导出图形活动，原生 Surface、Java21/LWJGL3.3.3/MobileGlues 固定探针，真实 OpenGL 红绿清屏、像素回读、交换缓冲；CI 保留 JVM 回归。新图形代码尚未编译或执行验证。

CI 46150928165 (74726a2)：图形探针 javac、APK 构建、双 ABI 检查及 Android Java8/17/21 回归均通过；原生图形活动 surfaceChanged 中 Logger.begin 抛出 IOException: No such file or directory，未执行 OpenGL。对照固定上游 JavaGUILauncherActivity 先创建日志文件的做法，改为显式创建并检查应用私有 cache 日志文件，再绑定 Surface，补充 CI 读取该日志。保留所有像素校验。新 CI 待验证。

CI 46152031137 (3fd5ee8) 全部通过；Java8/17/21 回归与真实 Android x86_64 LWJGL3.3.3 像素回读、交换缓冲成功。实际标记 CHEEMS_GL_OK，GL 4.0.0 MobileGlues 2.0.0，Renderer Android Emulator OpenGL ES Translator (Google SwiftShader) | OpenGL ES 3.0。本轮在已有图形探针增加 GLSL150 编译链接、VBO/VAO、2x2 四色纹理、带深度附件的 FBO、深度遮挡绘制、四象限像素验证及 FBO 到真实窗口的 blit/回读；保留基本测试、原子发布完整结果、CI 严格检查高级标记。新代码尚待 CI 编译及运行，不代表完整 OpenGL 或 Minecraft 通过。

CI 46153992964 (21b4df0) 全部通过，Android x86_64 实际 CHEEMS_GL_OK / Shader texture VBO VAO FBO depth verified，Java8/17/21 回归通过。进入第四阶段，新增独立 Dart OAuth authorization code + S256 PKCE、state/一次性回调校验、Xbox/XSTS/Minecraft token、正版 entitlement/profile 校验和 mock 测试；CI 增加账号测试。新代码待 CI；无真实注册 ID、浏览器入口、持久化或真实登录验证。

CI 46155683017 (b776bb1) 账号 mock 测试和 JVM/图形回归通过，真实授权仍未接通。按用户要求开始第五阶段并行开发：新增 1.21.1 正版数据校验后的启动计划，Java21/固定入口检查、便携依赖 classpath、排除桌面 LWJGL、独立实例及资源路径、游戏参数模板和会话门槛；测试只使用合成文件，不执行游戏、不传真实凭据。新 CI 待验证。

46158191487 已通过合成启动计划和模拟器图形回归。本轮实际读取 Mojang 官方目录和 1.21.1 JSON，SHA-1 dfd8a7b2515a97eeea2c32af7645bc7794911eec 与目录匹配。新增并行 official-install CI，以真实 GameInstaller 下载校验，再从磁盘生成启动计划，结束后删除下载文件。完整安装结果待 CI。

46170471505 的官方 1.21.1 安装、asset index 17 和 41 项 classpath 校验通过，模拟器 GL 回归通过。对照官方元数据与上游 JAR，原图形路径仅有 core 和 merged，缺四个单独模块。本轮将移动模块组装接入真实图形 JVM 调用，并让模拟器解析四个模块的代表类。本地主机 Java 21 编译 GraphicsProbe 和 MobileClasspath、真实上游 JAR 类解析及缺文件拒绝测试通过；bash -n、Python 语法与 git diff --check 通过。模拟器新版待验。

46176458830 已在 Android x86_64 解析移动 LWJGL 模块。现将官方安装任务与模拟器放到同一 runner，只把启动计划中校验过的 JAR 按原顺序暂存到模拟器私有缓存。Java 21 加载官方 Main、检查代码来源和 public static void main(String[]) 签名，不调用游戏入口。本机用真实且通过 SHA-1 校验的客户端和库复现默认包签名冲突，诊断程序迁入独立包后相同 Java 21 检查通过。bash -n、工作流 YAML 解析、git diff --check 通过。安卓执行待 CI。

46183162081 已在 Android x86_64 验证官方 Main 来源和签名。现接入系统浏览器、限定 HTTPS 回调、现有 PKCE 与所有权校验、内存会话及退出入口。本地在固定上游源码分别运行 prepare_host.py，验证有配置和无配置的清单，git diff --check 通过；未执行真实账号登录或世界测试。

46186523556 通过含浏览器插件的构建及安卓 x86_64 官方 Main 解析。新增 ART 到内嵌 Java 的匿名管道参数传递，图形测试现经同一入口调用。JVM 命令行仅含固定目标和描述符。宿主 Java 21 编译通过，用真实管道和替身 Main 验证空串、Unicode、含空格路径及 50KB 参数，截断、计数越界和尾随数据测试通过。Android 管道回归待 CI。

46188615295 已验证 Android x86_64 管道、官方 Main 解析及图形回归。本轮接通启动页的已授权会话、1.21.1 数据复验、Java21 组件准备、独立游戏进程及固定 Minecraft main 调用。会话参数经仅同 UID 能消费一次的 Binder 和匿名管道传递；诊断走同一跨进程通道以便 CI 回归。本地使用 Android API 28 android.jar 编译 GameArgumentBinder、JvmArguments 通过，git diff --check 通过。新版尚待 CI、真实登录、ARM64 世界及触控验证。

46196930025 (42ff45a) CI success：游戏启动桥已编译且 Binder/管道、官方 Main 解析、JVM/图形回归通过；没有真实账号或游戏世界测试。第六阶段首轮新增默认 Android 触控覆盖层，GLFW 键码 W/A/S/D/Space/E/Escape/Shift、鼠标左右键、抓取状态下相对视角、菜单绝对指针、各指针独立动作及暂停/取消释放；图形诊断等待 adb 实际 MotionEvent 并要求内嵌 JVM 收到 W/鼠标按下释放及 cursor 回调。新版 CI 尚待验证。自定义布局、真正多指事件验收、输入法与世界仍待完成。

46199184906 的 x86_64 模拟器已创建触控就绪文件，五个 GLFW 回调标志均超时。旧脚本依赖从流式 logcat 提取布局范围，诊断未记录手势是否已注入。本轮改为直接读取诊断 Activity 写入私有缓存的屏幕范围，在注入前打印坐标，记录覆盖层收到的按下与抬起，并为回调等待单独设限。保留全部 JVM 回调验收条件。本地 bash -n、git diff --check 和带 CRLF 的真实布局范围样例脚本测试通过，设备复验待 CI。

46202397035 (2b18421) 账号 mock、官方安装、APK、Java8/17/21 及高级图形全部通过；触控诊断真实 GLFW 五项标志 [true,true,false,false,false]，仅覆盖层一组 down/up，W 按下释放已确认，鼠标和光标未确认；尚不能判定鼠标 native 桥损坏。此次明确设置 GLFW 正常光标模式，等待 JVM 写出 W 确认文件后才分离注入菜单 tap/swipe，最多三轮，新增触控命中动作/释放及窗口焦点日志。保留五项回调检查，不跳过测试。新 CI 待验证。

按用户建议改用无可见鼠标指针的直接触控：Android overlay 使用 TYPE_NULL pointer icon，未抓取时隐藏全部游戏按键，菜单/背包触摸按下先发绝对坐标再发左键、移动跟随并在抬起坐标释放，保留抓取模式的相对视角与按键。诊断设置 GLFW_CURSOR_HIDDEN，要求先收到非零坐标再收到按下释放，检查隐藏模式及原有全部回调。589a53c 的 CI 在本轮开始时仍运行；新提交尚未设备验证。游戏菜单和背包实际操作仍待授权测试。

46204147330 (589a53c) W down/up 已通过，随后三次菜单注入时 mCurrentFocus=ImmersiveModeConfirmation，mFocusedApp 仍为 CheemsGraphicsActivity，确认 Android 全屏教程抢占输入。46204288548 (0f19f8a) APK、官方安装、Java8/17/21 和高级 GL 均通过，但五项触控回调全 false，未记录覆盖层手势；该轮无直接焦点证据。仅在一次性 CI 模拟器图形测试前预确认 immersive_mode_confirmations，并检查实际游戏窗口焦点后注入 W/菜单手势，失败输出焦点诊断。不修改无指针交互、不减少验收条件。新 CI 待验证。

46205854573 (069fe4c) 成功：模拟器确认全屏教程后，真实 ADB W 和直接触摸回调、隐藏 cursor 模式、高级 GL、官方 Main 解析、Java8/17/21 回归均通过。第六阶段第二轮新增 debug-only 固定 Android 多指 MotionEvent 序列，经真实 View hierarchy dispatchTouchEvent，在嵌入 JVM 中检查 W 持续、Space 与 W 重叠、抓取视角移动、Space 先释放、W 释放及第二次 W CANCEL 清理。保留 ADB 单指测试，新增失焦释放。新 CI 尚未执行验证；多指是合成 Android 事件而非外部真实手指/OS 注入，不能视作 ARM64 实机或 Minecraft 游戏验收。

46207706669 (bba0d74) CI success，日志真实标记 Synthetic Android multi-touch movement look jump cancel verified；仍是合成多指事件。按用户要求将固定 WASD 按键替换为左侧八方向圆形虚拟摇杆，中心死区带滞回、方向变化只发送差异按键、松手/取消/失焦归中释放；保留其他键与无指针直接触摸。ADB 单指测试改为从摇杆中心上拖，合成多指测试额外检查 W+D、D 释放、A/S、归中及重复/相反方向冲突。新版 CI 尚未验证。真实游戏、ARM64 及自定义布局仍待验收。

46209858415 (5922708) APK、官方安装、Java8/17/21、高级 GL 成功；触控阶段未注入 ADB 摇杆手势，mCurrentFocus 始终为 Application Not Responding: com.google.android.apps.nexuslauncher，JVM 五项回调全 false。新增仅 CI 且确认 qemu 的精确 HOME ANR 有限恢复（最多两次 force-stop 指定桌面进程），等待真正游戏窗口焦点，连续失焦 45 秒明确报环境阻塞。不会关闭全局 ANR、不会处理游戏自身 ANR，不变更摇杆或通过标准。新 CI 待验证。

46212838695 (47f57ea) CI success，虚拟摇杆方向/归中、合成多指与直接点击标记全部通过。此轮连接 Flutter 已保存布局到游戏 Activity，通过 bounded JSON 传递并校验键名/坐标/尺寸，编辑预览按 native 相同中心坐标与半径绘制，固定摇杆与旧 v1 WASD 迁移；文本保留不执行，未支持的旧键不进入运行布局。新增 Dart 迁移测试及合成自定义 Q 按键位置的实际 GLFW 回调验收。尚待 CI，真实账号启动与布局完整跨层实测仍未完成。

46214995505 (215ba8a) 账号 mock 7 项通过；Flutter 布局测试编译在 control_layout.dart 第9行失败，字符串尾部被代码生成时的替换字符串语义截断，后续 APK/模拟器均未运行。此次改用直接 ASCII code-unit 校验，保持 WASD 排除及特殊键白名单，补充合法/非法键名回归。已核对实际提交源码；本地环境无 Flutter/Dart，完整编译和模拟器验证待 CI。

46215566495 (a7cd8c0) 账号7项、启动/布局6项单测（含4项新布局测试）、Flutter AAR、APK、双ABI静态与官方安装均成功。模拟器 Java8 未产生结果；同一 PID 4811 内线程 4881/4898 重复进入 JLI_Launch，随后 ExitActivity，未运行后续图形和布局回调。对照固定上游 JavaGUILauncherActivity，onCreate 每次调用 startModInstaller，无单次启动保护；界面重建是可能触发原因，尚未直接证实。本轮对固定 debug probe 加进程级 AtomicBoolean CAS，在创建线程前拒绝重复请求，保留游戏/图形/布局测试与原有授权条件。不在同一进程重试 JVM，失败由 CI 如实报错。新 CI 待验证。

a4e2db6 的运行 46220439044 已完成编译、双 ABI 静态检查和官方资源校验，记录时模拟器步骤仍在执行。给默认触控布局增加可移动的上一格和下一格，通过 Android 触摸按下发送一次 GLFW 滚轮事件，已有 v2 布局仍按保存内容加载。诊断对两次触摸的真实 GLFW 回调方向、顺序和数量作断言。本地使用 Java 21 编译器及固定上游 LWJGL jar 编译 GraphicsProbe、EmbeddedMain、JvmArguments 成功，bash -n runtime/emulator_smoke.sh 与 git diff --check 通过。新增模拟器断言及世界内换格仍待验证。

46221583757 (f0c1574) 通过 x86_64 模拟器回归，日志中两个 OAuth 构建变量为空。该构建因此隐藏登录入口。第七步添加手动真机候选任务，要求已配置的 OAuth 应用，使用单次独立测试签名，模拟器通过后核对 APK 实际签名并保存测试包、提交、运行号和 SHA-256。本地 YAML 解析、全部 run 步骤 bash -n 与 git diff --check 通过；真机与候选构建待执行。

46223293800 首次运行的授权与启动准备单测通过，Flutter AAR 在 Maven Central 下载 Kotlin BOM 时返回 HTTP 429，尚未进入 APK 构建。已重新运行该提交，并为后续构建添加仅在 Gradle 明确报告 HTTP 429 时生效的有限退避重试。新提交的 CI 与 ARM64 真机仍待验证。

46223293800 重跑通过；46224367443 (b7076b5) 完成 APK、双 ABI 检查和 x86_64 Java 8/17/21、图形及热栏测试。本轮真机候选构建增补 APK 实际验签证书对应的 assetlinks.json 与回调地址。本地已完成 YAML 解析、构建段 bash -n、合法指纹格式和非法值拒绝测试。实际授权仍待 Minecraft 审核结果，尚无 ARM64 游戏证据。

46230325125 (76c56b8f) 的 APK、双 ABI 及 x86_64 图形和触控回归已通过。增加已安装 APK 的字节摘要校验，并接入模拟器安装步骤；同一命令也适用于 ARM64 验收。bash -n 通过；本地模拟 ADB 验证同一文件通过、不同文件拒绝。真实设备执行待验证。

46235073256 (38157f2d) 模拟器四次安装均匹配同一 SHA-256，图形回归通过。本轮为真实游戏启动增加固定阶段日志，可定位运行时、类路径、游戏目录、会话传递或 JVM 启动故障。完成 git diff --check，Android 编译与真机阶段日志待验证。

46236436897 (003bdd35) 编译与 x86_64 回归通过，四次安装均匹配摘要，图形与热栏通过。将候选 APK 的单次签名和验签纳入普通 CI，可在 Minecraft API 审核期间验证签名与安装流程。工作流 YAML 解析、各 run 段 bash -n 及 git diff --check 通过，新 CI 尚待结果。

46246769491 模拟器通过，APK 证书匹配失败。改为直接设置固定上游的 customDebug 签名配置，验签失败时输出预期和实际的公开证书指纹。本地确认上游配置匹配、Python 和 YAML 可解析、工作流 Bash 语法通过；待 CI 验证真实 APK。

46250013806 模拟器四次安装摘要一致、图形回归通过。验签命令成功返回，但脚本未从其文本输出中读到指纹。改用 Android SDK apksig 的 ApkVerifier 直接校验 APK 并对唯一签名证书计算摘要。YAML、bash -n 和 git diff --check 通过，编译及真实 APK 验证待 CI。

2026-12-01：用户提供标题 AppID Review Complete (11.30.2026) 的 Mojang Enforcement 审核邮件截图，正文表明本批申请满足要求并获准加入 allow list。记录为用户报告审核通过，尚未通过真实服务验证具体 client ID。最新运行 46531235072 (1a5cab3f) 成功，签名校验、双 ABI 静态检查、四次模拟器 APK 摘要、图形、自定义布局、热栏和官方 Main 解析通过；日志中 CHEEMS_MICROSOFT_CLIENT_ID 与 CHEEMS_AUTH_HOST 为空，device_candidate 未选中，无可授权的归档候选。下一步由用户配置已获准的公开 client ID 和实际注册 HTTPS 回调主机，手动候选构建，再部署对应证书的 assetlinks.json。此轮仅记录验收状态，不修改运行代码，不宣称真实登录或游戏通过。

2026-12-01：用户确认 GitHub 的 Client ID 已从租户 ID 修正为截图中的应用程序（客户端）ID，回调主机已配置为独立 Pages 站点，微软移动/桌面应用 HTTPS redirect 已保存。具体批准 ID 和在线授权仍待验证。GitHub 默认分支 main 不含 runtime-experiment.yml（API 404），手机/桌面均无 Run workflow 按钮。仅在 runtime-preview 的现有 push 工作流增加显式 [device-candidate] 提交标题前缀作为手动候选的等价触发；三个候选门槛统一，保留非空配置检查、模拟器回归、APK 签名核验及候选归档。普通提交仍不归档候选。此提交按用户授权请求构建；本轮未实际编译或验证登录，需 CI 完成。

46602506150 (c167395) 配置候选构建成功，签名/模拟器回归通过，归档 15464683698。用户已部署对应 Pages assetlinks 文件并在 ARM64 手机实际收到 java_ownership_not_verified；此错误仅在 Microsoft/Xbox/XSTS/Minecraft 令牌服务成功且权益响应未符合白名单检查后出现，未完成有效会话。用户报告浏览器自动选中未购买游戏的账号，无法切换。依据 Microsoft OAuth 文档加入 prompt=select_account，每次显式选择账号，新增请求参数断言，所有权失败提示明确提示选已购买账号；不改变权益/身份/PKCE/家庭政策校验。新候选 CI 尚待验证；每次候选签名独立，更新后需重新部署同次关联文件；不要未经备份卸载现有 APK。首个实际游戏版本仍仅 1.21.1。

46616385838 (ad65d4f) 候选 CI 成功。用户明确希望点击登录后显示微软官方登录页面，并报告仍无法登录，未提供新的失败码或确认已安装该次候选/更新签名关联。按 Microsoft 官方 OAuth 文档将 prompt=select_account 改为 prompt=login，要求交互式重新认证；同步更新参数断言。仍使用系统浏览器与官方 HTTPS 页面，保持 PKCE/state、正版权益与家庭安全校验。新 CI、网站签名、真机回跳及权益尚未验收。

2026-12-01 用户截图显示 Android 默认打开已开启但已验证链接为 0，实际回调落入 Pages fallback。当前 manifest 已有 autoVerify，临时签名每次不同是已确认的设计缺陷，线上文件未能从本会话访问，尚未证明具体失败原因。本轮候选强制由维护者私密 GitHub Actions secrets 提供持久 PKCS12 签名（alias cheems-device），发布仅含公钥指纹的独立归档，要求线上 HTTPS 200 JSON、无重定向且指纹/包名匹配；最终实际 APK 验签后的文件与预检一致才允许归档。普通诊断仍临时签名。未配置 secrets，不宣称新候选或真机验证成功；新增合成单测待 CI。

46622129401 (02cdbab) 普通诊断 CI 成功，两个关联 matcher 单测、OAuth 模拟、双 ABI、四次相同 APK 摘要、JVM 8/17/21、图形、自定义布局与热栏通过；固定签名、线上域名检查及候选归档均跳过。新增候选专用的全新 API34 模拟器 App Links 验收：安装实际 APK，轮询 pm get-app-links 的 verified 状态，不调用人工批准/强制验证命令，再以无包名的系统 URI resolver 确认 CallbackActivity。成功 marker 为 CHEEMS_AUTOMATIC_APP_LINK_VERIFIED。另提供维护者本地一次性签名设置脚本，使用 GitHub CLI 安全写 secrets，拒绝覆盖既有签名；不生成或传输私钥于聊天。尚未运行新脚本或候选，缺维护者 secrets 配置。

46626495870 (e813ad0) 失败于模拟器 runner 将多行 script 的 if 独立执行，/usr/bin/sh 报 expecting fi。改为单行调用独立 bash emulator_suite.sh，保留候选自动链接检查及全部 JVM/图形回归。用户要求扩大横屏 UI、去黑边而不改配色：原生 Flutter Activity 使用现有浅绿窗口主题、允许横屏 cutout 区域，Flutter Android edge-to-edge 与 SafeArea 保护内容，缩小首页导航栏及外边距、增大主标题，启动检查减少重复顶部 inset，系统应用名称改为 Cheems Launcher。配色及功能未改；新 CI 和真实截图未验证，签名 secrets 仍需维护者配置。

46629519519 (3dd971c) 普通运行层 CI 成功；签名配置与候选均未执行。用户要求保持 UI 配色并优化登录与下载。首页微软按钮直接调用官方浏览器授权，不再依赖选择版本/进入启动检查；防并发授权。安装器从固定 8 文件批次改为默认 12 个持续 worker（上限16），网络临时错误最多重试2次，进度回滚失败尝试，256 KiB 缓冲减少逐 chunk flush；仍校验官方 HTTPS、长度与 SHA1、复用已校验文件，不更改服务器或授权。新增慢客户端不阻塞其他 worker、临时 HTTP 重试的 mock 回归，并纳入 runtime CI；所有新测试及真实吞吐尚待验证。固定签名仍需要维护者配置 GitHub Secrets，候选前置提前报错，不能声称已修复真实回跳。

2026-12-01 用户报告最新可下载 APK 名称、图标和微软登录退回。核实 386320f 的 Mod Center Android Preview 46633165564 成功并上传 85,152,022 字节 UI 预览归档 15481106864；其工作流明确使用 CHEEMS_EMBEDDED_RUNTIME=false 且不配置微软 client ID，独立 package win.cheems.modpreview。同期运行层 46633164895 当时仍在模拟器回归且无归档，不能断言用户安装的具体 APK，但唯一新可下载包是 UI 预览。调整两个 CI 名称/摘要，普通 Mod UI 构建仍测试但不自动上传 APK，只有明确请求 [mod-preview] 或 dispatch 才归档，名称明确无登录/游戏。未改变配色、图标源文件或运行层逻辑；仓库树未发现独立原有品牌图标文件，不能伪造恢复。固定签名仍阻塞候选归档。新工作流待 CI。

46633164895 (386320f) 完整普通运行层 CI 成功。46634993000 (473088c) Mod UI 诊断成功；46634992992 APK 编译成功、模拟器启动和首次安装 Success，但紧接 APK 摘要不匹配且诊断全部 ADB offline，未执行 JVM 探针，无法确认读取到完整字节或真正 APK 不一致。将 adb exec-out 流式摘要改为带超时、检查成功状态的 adb pull 至临时文件，核对长度及 SHA256，最多三次传输恢复；在线完成读取且摘要不同仍立即失败，不跳过校验。新增 mock 匹配、失败后重试及真实不匹配拒绝测试，纳入 CI。未改 UI、登录、下载或签名门槛；本轮尚未运行新 CI，固定签名仍阻塞完整候选。

46637478442 (f08fb12) 普通 CI 成功，安装包读取 mock、JVM/图形与签名校验通过，无候选归档。用户明确要求直接生成 APK、不配置手机终端。新增显式 [device-test] 一次性测试模式：保留现有官方 OAuth 配置、完整运行层及全部普通 CI/验签，使用每次随机的临时签名，归档同一 APK、公开 assetlinks.json 和明确 TEST-ONLY.txt。正式固定签名候选及线上关联、Android 自动验证门槛不变。临时测试包无法证明自动回跳，登录测试必须先部署匹配关联；旧 APK 与新证书不兼容时先备份，不自动卸载。此提交显式触发临时测试构建，新 CI/归档待验证，非可玩发布。

46655949096 (6fa2138) 完整运行层 CI、模拟器和临时签名归档通过，未证明 ARM64 游戏。本轮修复设备码授权失败时通用错误吞掉微软数字错误码的问题。新增两项 mock 回归覆盖申请设备码和轮询失败；仅显示有限数字错误码，过滤服务器描述。git diff --check 通过，Dart 测试待 CI。

2026-12-02：真机截图显示微软网页授权完成后，App 在轮询令牌时报告 device_token_network_or_response_error。令牌轮询现对连续连接异常和超时执行有限退避重试，超时会取消请求；界面分别显示连接失败和超时。Dart 独立包以 package:test 运行同一授权测试源码，dart analyze 无问题，13 项测试通过，覆盖模拟断连后恢复与持续断连。git diff --check 通过；Flutter 构建、真实登录和 ARM64 游戏待验证。

首页及版本详情启动按钮现在直接调用运行层。首次默认选择支持的 1.21.1。Xbox 401 提取数字 XErr，提示玩家档案或家庭授权问题。git diff --check 通过，设备验证待完成。

修正关闭登录错误框时丢失错误的路径，令牌轮询的其他 Exception 保留请求阶段。git diff --check 通过，尚未构建或真机验证。

2026-12-02：移除独立启动检查页面，首页与下载页统一使用直接启动按钮。成功验证 Java 所有权后缓存档案名称和 UUID；无活动会话时可使用缓存进入单人游戏，同一实例目录，启动参数禁用多人游戏和聊天，令牌只用于在线会话。断网时 1.21.1 目录用固定官方元数据。独立 Dart 分析通过，授权及启动计划 15 项测试通过，git diff --check 通过。Android 构建和真机离线世界待验证。

aaf571f 真机反馈 xsts_http_401。按微软 Xbox 身份验证文档补齐两次请求的 x-xbl-contract-version，并在没有数字子码时保留格式有效的 Xbox MS-CV。首页已验证账号可切换为完整离线单人，重开后重新授权不必先删除缓存。git diff --check 通过，自动化测试、打包及真机结果另行核对。

2026-12-02：FCL/HMCL 对照分析后开始阶段1，最新已知真机错误为 XSTS HTTP 401，发生在权益校验前；15bf48df 的 CI 46882050053 已成功并有临时 APK，但真实登录从未成功。改造设备码弹窗显示实际认证阶段，取得微软令牌后不再展示设备码；错误码与经严格格式校验的 Xbox 请求编号可复制，不包括令牌、设备码或服务器正文。Xbox 和 XSTS 的 401 即使有数字子码仍保留有效请求编号。新增无效编号拒绝、Xbox 401 及拒绝后不继续请求的 mock 断言。保持应用 ID、权限、所有权及家庭限制、主界面与运行层不变。未更改权益名称规则；新测试与 APK 待 CI，真实拒绝根因尚不确定。

2026-12-02 用户报告 f130876 阶段 device_token / device_token_request_failed，源代码对应 _pollDeviceToken 的非 TimeoutException、非 http.ClientException 的 Exception 分支，未证实 TLS 或网络为真实原因。针对 Dart IO 原始 SocketException/HttpException 与 502/503/504 添加有界退避重试，TLS 异常单独提示且拒绝继续，不改证书验证，格式错误单独分类。测试覆盖 socket/gateway 后恢复及 TLS 不重试；Flutter 测试与实际 APK 尚待 CI。官方协议字段保持不变，不更改 UI 主界面、所有权和家庭授权门槛。

2026-12-03：用户截图显示现有 Cheems 首页微软账号及玩家名称、离线单人入口，证明 UI 已取得已验证会话；实际构建号未确认。随后点击开始游戏停在校验游戏文件。源码确认原 inspectLocalGame 逐文件串行校验 SHA1，已有进度回调未传递到首页，失败原因也被通用错误覆盖。改为4个有限并行读取 worker，保留每个文件大小、SHA1及元数据校验，进度节流并传递到启动按钮；区分 Java 准备与启动阶段，缺失/损坏文件持久弹窗，下载页复用已验证文件，PlatformException 显示固定错误码。新增进度与缺失文件回归断言。未修改认证、签名、主界面配色或授权条件；真实卡住根因和新 CI 尚未验证。

真机已进入 Minecraft 欢迎页。游戏 Activity 创建时即绘制摇杆和按键并处理命中，空白区域仍支持菜单直点。

首页支持直接离线登录，首次进入可用本地昵称试玩；已有微软验证档案继续使用原身份离线单人。增加首次登录、持久化和启动参数回归。git diff --check 通过，真机验证待进行。

加入 FCL JSON 单键导入，菜单轻点抬手确认；git diff --check 通过。

首页后台预装内置 Java；按版本元数据选择 JVM，兼容旧参数格式。

对照 FCL TouchPad CLICK 分支，先定位光标，触下与抬起各延迟 33 ms 按帧派发。git diff --check 通过。

2026-12-03 用户要求直接替换为 FCL 虚拟按键而非仿制。第一批直接源码移植：固定 FCL revision 0f94228eb3167dfe179c9ac8dbb094666a548f72，CI 从实际 ControlDirection.handleAngleEvent、ControlButton.handleKeyEvent、TouchPad CLICK switch 提取方法并适配成 GPL FclInputCore；现有 Android View 调用该实现替代八方向、按键输出、菜单点击调度，保留多指引用计数、生命周期释放、现有布局和坐标桥。新增独立 javac 测试及 GPL 许可/生成源码归档，原 JVM 回归不跳过。全 FCL View/编辑器/样式/组合键 UI/分组尚未迁移，真实菜单触屏未验证。登录、Java、下载和首页不改。新 CI 待验证。

2026-12-03 第二批 FCL 输入移植：基于 4585ab2 的实际 FCL ControlButton 输出键列表，将原先仅支持单键的 FCL pressEvent.outputKeycodes 导入、编辑、Dart 持久化/运行序列化和 native View 同步扩展为最多8个普通按键的组合键。每个 pointer 使用已移植的 FCL KeyOutput 发送有序列表，保留引用计数与全释放；滚轮仅单独绑定，WASD 继续由摇杆负责，暂不导入 autoKeep/autoClick。真实 GLFW 诊断由 Q 扩展为 Ctrl+Q 同时按下与完整释放，新增 Dart 导入与组合键校验。第76版 CI 47096072351 尚在运行，新增测试也未执行；完整 FCL View/样式/编辑器、分组、摇杆布局仍未迁移。认证、Java、下载及首页不改。

2026-12-03 第78版第三批 FCL 移植：V76 47096072351 已成功并有完整归档 15714641455；V77 仍在运行。固定 FCL 源码提取 ControlButton.refreshStyle 的 GradientDrawable 设置序列和原始默认控制器样式，生成 FclButtonStyle.java；游戏中普通/按下分别使用 FCL 背景、边框、圆角、文字色/字号，触点状态决定按下外观。FCL JSON 命名 buttonStyles 的12字段保留到现有布局及编辑预览，Dart/native 对颜色和尺寸边界归一化；旧布局默认使用 FCL 默认样式。新增导入/持久化测试，APK 附生成源码与许可。布局仍由 Cheems View 管理，尚未移植 FCL 完整控件、样式编辑器、分组及方向样式。登录、下载、Java 和主页不改。V78 尚未构建验收，实际视觉和触控未验证。

2026-12-03 V79 第四批移植：V76、V77 CI 已成功，V78 仍在执行（47098879348）。依据固定 FCL ControlButton.refreshBaseInfo 与 BaseInfoData 保留独立宽高，不再将 FCL 按键压成方形。导入时归一化，预览、持久化、native 绘制和命中一致；旧存档兼容。加入矩形尺寸 Dart 回归、将 Ctrl+Q 的 JVM 诊断触点移至矩形边缘（旧方形外）。未执行本地 Flutter/Android 构建，CI 和真机待验证。登录、Java、下载、主页不改。

2026-12-03 V80 第五批：V78/V79 CI 仍在执行。参照 pinned FCL ControlDirection.getSize、refreshBaseInfo 和标准方向事件模型，导入单个可见 WASD 方向控件的位置和宽度，保留旧布局默认摇杆，可拖动/调整大小并保存。native 解析独立方向记录，换布局前释放所有按键，实际绘制/命中/方向计算共享位置。新增 Dart 方向导入回归，合成多指诊断移至新摇杆位置并检查几何、取消与方向转换；未运行本地 Flutter/Android 构建，CI/真机待验。仍使用圆形摇杆，不迁移 FCL BUTTON/ROCKER 样式、跟随、蹲键和任意绑定，登录/下载/Java 不改。

2026-12-03 V81 第六批：V78-V80 CI 在本轮开始时仍执行。CI 生成真正 FCL ROCKER 绘制与比例公式 FclRockerStyle.java，接入宿主与源码归档；导入命名 ROCKER 样式，预览和运行层保存九字段，颜色/圆角/边框/杆体大小可随布局传递，默认来自上游控制器。新增 Dart 样式回归；未本地执行 Flutter/Android，CI/真机待验。BUTTON 方向布局仍以摇杆呈现，跟随、锁定、分组和完整编辑器未迁移。登录、下载、Java 不改。

2026-12-03 V82 第七批：V78-V81 CI 尚未完成。参照 pinned FCL ControlViewGroup、ControlButton.handleTickEvent 和 BaseInfoData 导入隐藏组、名称、初始可见性和 pressEvent.bindViewGroup 切换/强制显隐，支持纯分组键。运行层绘制与触摸共同判断可见性，隐藏时释放已有按键；编辑器显示组信息。增加 Dart 分组序列化回归，合成触摸先打开隐藏 Ctrl+Q 组再验证真实 JVM 回调。未本地编译/设备测试；不含完整组编辑、click/long/double 绑定、多方向控件；认证/Java/下载不改。

2026-12-03 V83 第八批：V78-V82 CI 在开始时仍执行。参考 FCL EditViewGroupDialog、ViewGroupDialog 和 ViewManager，接入分组编辑、选中控件移组、新组、组名与初始显隐一致更新、单控件显示规则、普通按下 toggle/show/hide 绑定编辑与纯分组开关创建；新增 Dart 模型测试，沿用旧 JSON 与 native 解析，不改认证/Java/下载。分组元数据仍随成员持久化，最后成员移出后不保留独立空组；非原生 FCL 完整编辑器，未执行本地 Flutter/Android 或真机测试。
