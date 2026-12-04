# Cheems Launcher Android ARM64 测试版

- [下载 APK（cheems.6）](https://media.githubusercontent.com/media/Cheems-gta/Cheems-Launcher/android-fcl-preview-download/Cheems-Launcher-1.3.5.0-cheems.6-arm64.apk)
- [下载对应源码](https://media.githubusercontent.com/media/Cheems-gta/Cheems-Launcher/android-fcl-preview-download/Cheems-FCL-base-source-cheems.6.tar.gz)

适用于 Android 8.0 及以上的 ARM64 手机，可覆盖安装 `.5`。安装后首次打开会显示 Cheems 的用户协议与隐私政策。FCL 的开源运行层用于版本安装、Java 运行、游戏启动和游戏内控件，基于上游提交 `fc3cfc5`，许可为 GPL-3.0。

此版补齐了影响离线账号存储的 Android 插件。断网时能读取已安装的版本并提交离线单人启动请求。首次下载游戏仍需联网。微软设备码登录使用 Cheems 原有的应用配置。

已通过自动化测试，覆盖首次确认协议、保存离线账号、无网络时打开本机版本和向 Android 发送离线启动请求。真机进入 Minecraft 世界仍待验证。
