# Cheems Launcher Android ARM64 测试版

- [下载 APK（cheems.15）](https://media.githubusercontent.com/media/Cheems-gta/Cheems-Launcher/android-fcl-preview-download/Cheems-Launcher-1.3.5.0-cheems.15-arm64.apk)
- [下载对应源码](https://media.githubusercontent.com/media/Cheems-gta/Cheems-Launcher/android-fcl-preview-download/Cheems-FCL-base-source-cheems.15.tar.gz)

适用于 Android 8.0 及以上的 ARM64 手机，可覆盖安装 `.14`。运行层基于 FCL 提交 `fc3cfc5`，许可为 GPL-3.0。

- 使用 ZIP 条目流读取 Forge 安装包的配置、内嵌库和处理器资源。
- 下载先在目标目录写入临时文件，通过校验后再替换正式文件。重试保留已通过校验的文件。
- 加载器安装失败时，尽量显示相关文件名和下载主机。界面及已有实例布局可以继续使用。
- 已验证文件提交回归测试、官方 Forge 52.1.21 安装包的资源和 APK 签名。该手机上的 Forge 安装仍待验证。
