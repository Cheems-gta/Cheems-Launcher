# Cheems Launcher 0.1.5 — 开发预览
非官方 Minecraft Java Edition 启动器。目标：Windows、Android、Linux、iOS、iPadOS、macOS，不包括 TV。

本版提供 Flutter 版本目录、搜索、筛选和选择版本；可下载并验证 Android 原型的官方游戏数据文件，但不能启动游戏。Rust 核心目前独立，下一阶段接入 UI。仅支持未来正版授权流程，不分发游戏资源。

## Android 构建
进入 Actions → Preview CI → Run workflow；成功后下载 Cheems-Launcher-v0.1.5-<短提交号> 工件，解压获得 debug APK。
本地需要 Flutter、Android SDK、JDK 17。进入 app 执行 flutter create --platforms=android --project-name cheems_launcher --org win.cheems .，删除生成的默认 test/widget_test.dart（保留 catalog_test.dart），为主 AndroidManifest.xml 添加 INTERNET 权限，再执行 flutter pub get、flutter test、flutter build apk --debug。
Rust 测试：cargo test --manifest-path core/Cargo.toml。
桌面和 iOS 平台尚未验证构建；iOS/iPadOS 游戏运行可行性待研究。
官方目录：https://piston-meta.mojang.com/mc/game/version_manifest_v2.json

## 虚拟按键
设置 → 虚拟按键编辑器：新增方框、自定义显示文字、键名或文字动作、拖动、大小与本地保存。实际游戏输入尚未接入。

## 下载预览
版本列表 → 点击版本 → 下载游戏文件。保存于应用私有目录，包含客户端、资源索引/对象、通用 Java 库、版本 JSON 及存在的日志配置。当前为 Android ARM64 数据下载原型，不下载桌面原生库，尚无 Java 运行层、正版登录或启动。移动端横屏，Android 大屏可能受系统方向策略限制。

新版在首页和设置中显示构建版本与短提交号，首页直接提供游戏文件下载入口；CI 在上传前检查 APK 实际版本与横屏 manifest。旧 debug APK 的签名可能不同，安装冲突时先备份数据，不要直接卸载。

首页与版本详情底部常驻“开始游戏”；当前它执行离线文件完整性检查并列出缺失运行条件，无法实际启动 Minecraft。横屏采用紧凑侧栏和固定操作区。
