# Cheems Launcher Android ARM64 测试版

- [下载 APK（cheems.10）](https://media.githubusercontent.com/media/Cheems-gta/Cheems-Launcher/android-fcl-preview-download/Cheems-Launcher-1.3.5.0-cheems.10-arm64.apk)
- [下载对应源码](https://media.githubusercontent.com/media/Cheems-gta/Cheems-Launcher/android-fcl-preview-download/Cheems-FCL-base-source-cheems.10.tar.gz)

适用于 Android 8.0 及以上的 ARM64 手机，可覆盖安装 `.9`。运行层基于 FCL 提交 `fc3cfc5`，许可为 GPL-3.0。

- 在「模组中心」选 Minecraft 版本和加载器，打开模组并点「安装」。在线安装会准备需要的加载器并从 Modrinth 下载必需依赖，完成后首页会选中该游戏实例。
- 手机里的模组可以用「导入 .jar」加入，适配的 Minecraft 版本及本地模组依赖由用户选择。
- 兼容当前筛选条件时，钠（Sodium）排在第一。模组列表优先显示已收录的中文名称，游戏内文本取决于模组的语言文件。
- Cheems Mobile 3 将疾跑移至右手区，背包跟随物品栏右端定位。以前手选的布局可在「触屏布局」中切换。

Flutter 测试与 Android 构建通过。Android 的 73 项单元测试中，71 项通过，两项既有 FCL 控件转换对拍仍失败。手机上的模组启动和触控布局仍待真机验证。
