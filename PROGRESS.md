# 当前进度
v0.1.0：Flutter UI、官方目录适配器、Rust 独立解析模块、两组单元测试及 Android CI 源码。
2026-11-28：初始化 GitHub 仓库，准备提交源码。当前环境没有 Flutter/Rust SDK，尚无实际构建或设备测试结果。

v0.1.1：新增移动端虚拟按键编辑器、任意文字标签与文本动作、拖动、缩放、增删及本地保存；增加布局序列化测试。源码已准备提交，CI/实机结果尚未确认。

v0.1.2：加入版本详情、Java 要求、官方客户端 JAR 下载、进度、重复下载校验及失败清理。增加 mock HTTP 测试。现有接口未返回可核验的 CI 结果；本轮未执行 Flutter/Rust 测试或实机测试。

CI 修复：运行 46132043170 的 Rust 测试成功；Android 在 Flutter 3.50.1 静态分析阶段因三个 material.dart 弃用 info 退出，未执行测试及 APK 构建。调整 flutter analyze --no-fatal-infos，保留 warning/error 阻断；新版构建结果待确认。

上一版 CI 46132621187：已查询到 core 与 android-preview 均 success。用户确认新版方向。
v0.1.3：增加 Android 游戏数据批量下载、资源索引、依赖规则、SHA-1/大小校验、文件复用与进度；移动端横屏及侧栏布局；增加 mock 安装测试。新版本 CI 和实机测试尚未完成。
