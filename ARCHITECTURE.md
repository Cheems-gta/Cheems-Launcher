# 架构
- app/: Flutter 自适应 UI，手机版底部导航、桌面侧栏。v0.1 使用临时 Dart HTTPS 目录适配器。
- core/: Rust 共享目录模型、解析与查询。下一阶段通过绑定或 FFI 与 Flutter 集成。
- 后续模块：下载校验、版本实例、正版登录、Java 管理、启动参数生成、日志。
- 桌面运行层：标准 Java 与 LWJGL；移动端需独立 JVM、图形和输入适配。
- iOS/iPadOS：共享 target，独立布局测试；验证受支持的运行方式与签名，不承诺完整 Java 运行能力。

- 虚拟按键：control_layout.dart 保存 Unicode 标签、键名/文本动作、相对位置及大小；controls_editor.dart 提供布局编辑及 SharedPreferences 本地存储。后续独立 input bridge 负责游戏内 key-down/key-up、文本输入、触控与多指；目前仅配置。

- v0.1.2 下载预览：Dart DownloadService 使用官方 HTTPS 目录中的 SHA-1 验证版本 JSON，再从官方允许域下载客户端 JAR；流式写入临时目录、长度及 SHA-1 验证后移入应用私有 versions 目录。当前仅支持客户端，不是完整实例；后续迁移到共享 Rust 核心。

- v0.1.3 Android 游戏数据安装器：解析官方资源索引和库规则，下载并校验客户端、通用 Java 库、资源对象及日志配置，保留版本 JSON；资源按哈希去重，最多 8 个并发任务，校验后复用。Android ARM64 原型排除桌面 natives；运行时适配独立。移动端请求横屏，Android manifest 声明 sensorLandscape。

- v0.1.5 launch_preflight.dart 校验本地版本 JSON、资源索引及所有 Android 数据计划文件；launch_page.dart 区分游戏数据完整与运行条件缺失，不调用未实现的 JVM。紧凑横屏固定操作区与本地版本选择持久化。

- runtime-preview：Flutter AAR 嵌入固定上游 Android 原生宿主；单独 MethodChannel 仅传递固定探针请求/结果，独立 JVM 进程；不传递游戏账号或任意命令。正式 UI 不改动。

- 运行层 CI 新增独立 Android API34 x86_64 模拟器 smoke test；仅 debug 实验宿主允许固定布尔探针请求，通过应用私有结果文件验证 JVM 实际执行；不传任意参数、账号或游戏文件。

- Java21 实验：固定 ABI 归档，独立运行目录及安装完成标记；APK 双 64-bit ABI 静态检查、x86_64 模拟器 Java8/21 回归。与正式 UI、登录流程隔离。

- 第二阶段扩展 Java17/21 共享安装实现，独立运行目录、ABI 与固定归档 SHA256，分别使用对应 Java class-file target 的固定测试 JAR，仍仅内部实验分支。

- 第三阶段：独立非导出 debug 图形进程，以原生 Surface 连接上游 GLFW，Java21 运行固定原创 LWJGL3.3.3 图形探针；使用真实 GL 像素回读标记作为初步验收，保持正式 UI 和账号路径隔离。

- 第三阶段高级诊断：固定原始 GLSL150 shader、VBO/VAO、四象限纹理、带深度附件的 FBO、遮挡验证和真实窗口 blit；完整像素断言成功后才原子写入高级标记，CI 保留 JVM 和基础 GL 回归。

- 第四阶段：独立 Dart 授权客户端，S256 PKCE/state、固定 HTTPS 服务链、拒绝未验证所有权和身份；会话目前只在内存，mock CI 与图形回归隔离，真实注册和 App Link/Keystore 作为后续阻塞。

- 第五阶段：独立 1.21.1 启动计划由已校验游戏数据生成，固定 Java21/入口，分离实例路径与共享资产，排除桌面 LWJGL，保留无凭据参数模板。实际启动桥未实现；会话门槛不等于真实授权验证。

- 第六阶段：原生游戏 Surface 上独立触控 View，逐 pointer ID 绑定动作、引用计数按键、暂停/取消释放；抓取时相对指针，菜单时绝对指针及左键。诊断使用同一 UI 与 GLFW 回调，adb 事件而非模拟回调，固定布局先行。

- 第六阶段采用移动端直接触摸：隐藏 Android pointer icon，菜单隐藏虚拟游戏按键；绝对坐标映射到游戏 Surface 后转为 GLFW 左键按下/释放，拖动更新坐标；抓取状态保持相对视角。诊断检查 GLFW 隐藏模式及坐标先于点击。

- 多指验证：保留 OS ADB 单指，额外在独立 debug 图形 Activity 中仅针对固定诊断生成多指 MotionEvent，经 View hierarchy 进入正常输入层；JVM 实际回调断言并发、视角及取消释放。真实游戏路径不执行该诊断。

- 默认移动 UI 改为八方向固定虚拟摇杆，中心死区滞回，独占移动 pointer，按键差异映射到 GLFW W/A/S/D；保持其他指针视角与交互，抬起、取消、失焦释放。回归含 ADB 上拖和合成多指方向转换。

- v2 自定义布局：保存归一化中心与大小，旧 v1 迁移去除 WASD 并补齐基础键；Dart 将支持的键盘/鼠标动作经 MethodChannel 和非导出 Activity Bundle 传递，native 验证最多48项并绘制/命中同一几何范围。诊断固定 JSON 的 Q 触控回调，游戏授权门槛不变。文字配置保留但不发送。

- FCL GPL-3.0 输入核心移植：CI 固定源码并提取真实方法，生成 FclInputCore；Cheems overlay 仅保留布局、View 生命周期、多指/GLFW 适配，现有事件核心由提取方法驱动。全编辑器与布局模型待后续移植。

- FCL pressEvent.outputKeycodes 有序列表适配为现有布局 action 的 + 分隔表示，Dart 和 native 双重校验；每个 pointer 的 FclInputCore.KeyOutput 使用完整列表并保持引用计数。原有单键存档兼容，滚轮仅单键，WASD 仍由摇杆负责。

- FCL ControlButton.refreshStyle 的 drawable 设置从 pinned 源生成 FclButtonStyle.java，默认值来自 upstream 控制器；12个样式字段经 Dart JSON 保持到 native，原有 View 绘制上使用 drawable 与 text sp。独立触点决定按下样式，命中范围保持原有。

- V79 FCL BaseInfoData 独立宽高：导入依据上游尺寸/剩余空间定位公式，按导入屏幕归一化为 fclWidth/fclHeight；Flutter 预览和 native 绘制/命中共享矩形及缩放边界。旧存档仍使用方形规则；不是完整上游原生 View 或动态 dp/reference 模型。

- V80 FCL ControlDirection.getSize/refreshBaseInfo 适配：单一标准 WASD directionList 控件以宽度计算正方形区域，导入归一化位置和尺寸，编辑器允许移动及缩放；运行层仍使用既有 FCL-derived 八方向圆形输入，不迁移原生方向 View、跟随模式、蹲键或任意映射。

- V81 提取固定 FCL ControlDirection 的 ROCKER GradientDrawable 设置及杆体比例/圆角公式；Dart 保存命名 ROCKER 样式九字段，预览与 Android 背景/杆体绘制共享字段。仍由 Cheems 圆形触摸区域和现有方向输出驱动，不含原生 BUTTON 九宫格、跟随或锁定。

- V82 FCL ControlViewGroup 与 BaseInfoData 可见性适配：保存每个控件所属组、初始显隐、ALWAYS/IN_GAME/MENU；普通 pressEvent 支持 bindViewGroup 的 toggle/show/hide（含纯分组键），绘制/命中共用状态，隐藏时释放本控件引用。完整组编辑器、其他事件类型及多方向控件待移植。

- V83 参考 pinned FCL EditViewGroupDialog/ViewManager，Flutter 编辑器接入选中控件新建组/移组、组改名和初始显隐、单控件可见性、普通按下绑定编辑与纯组开关新增；组元数据仍存储在非空组成员中，不支持独立空组或完整原生 editor。
