# 09 · 基岩版独立评估

- [BedrockLauncher.Core](https://github.com/Round-Studio/BedrockLauncher.Core/blob/5e7a7b2c9fe9ebfaa19036be9ae4f0e043fa534b/BedrockLauncher.Core/BedrockLauncher.Core.csproj) 目标为 net10.0-windows10.0.19041.0。不能在 ART 上直接运行。
- [BedrockBoot](https://github.com/Round-Studio/BedrockBoot/tree/dca340ecd8f7bb0ae04b50a39f9baa02e4984acd/src) 分为 Windows、Linux 及共用 .NET 库。UWP/GDK 安装和注册不能替代 Android 包管理。
- [PCL SE](https://github.com/Hydrogen-Peroxide/PCL-Symbio-Edition/tree/v2.18.1/LegacyLauncher/Modules/Minecraft) 有独立的 UWP、GDK、存档和隔离实现。未发现可直接嵌入现有 Android 进程的同等实现。

仅考虑未来通过 Android 的正式启动入口打开设备上已合法安装的游戏。由该应用负责其授权。不得推断 Java 版身份或本地档案代表基岩版所有权。此次不增加包可见性权限、不读写基岩版存档、不改 Java 启动协议。无新增二进制，无需数据迁移。实机可达性待确认。
