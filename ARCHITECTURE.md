# 架构
- app/: Flutter 自适应 UI，手机版底部导航、桌面侧栏。v0.1 使用临时 Dart HTTPS 目录适配器。
- core/: Rust 共享目录模型、解析与查询。下一阶段通过绑定或 FFI 与 Flutter 集成。
- 后续模块：下载校验、版本实例、正版登录、Java 管理、启动参数生成、日志。
- 桌面运行层：标准 Java 与 LWJGL；移动端需独立 JVM、图形和输入适配。
- iOS/iPadOS：共享 target，独立布局测试；验证受支持的运行方式与签名，不承诺完整 Java 运行能力。

- 虚拟按键：control_layout.dart 保存 Unicode 标签、键名/文本动作、相对位置及大小；controls_editor.dart 提供布局编辑及 SharedPreferences 本地存储。后续独立 input bridge 负责游戏内 key-down/key-up、文本输入、触控与多指；目前仅配置。

- v0.1.2 下载预览：Dart DownloadService 使用官方 HTTPS 目录中的 SHA-1 验证版本 JSON，再从官方允许域下载客户端 JAR；流式写入临时目录、长度及 SHA-1 验证后移入应用私有 versions 目录。当前仅支持客户端，不是完整实例；后续迁移到共享 Rust 核心。
