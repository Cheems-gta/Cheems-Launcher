# Cheems Launcher · cheems.38

[下载 APK](https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-38/Cheems-Launcher-cheems.38.apk) · [发布页和对应源码](https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-38) · [上一版记录](TEST-REPORT-37.md)

## 找到新版本

「版本 → 游戏下载」默认按发布时间从新到旧显示。可以输入 `1.21.` 找 1.21 系列，也可以直接输入 `1.21.11`。完整匹配排在搜索结果最前面。1.21.1 保留推荐标记。此前有图形兼容提示的版本被放在整个列表末尾，本版仅在对应行保留警告。

## 单独卸载 Mod

在「设置 → 管理与卸载 Mod」选游戏版本。只安装一个版本时直接显示文件。文件名前的目录名表示所属加载器。点「停用」可保留文件，点「卸载」并再次确认将删除对应的 Mod 文件。卸载前确认没有其他模组需要它。版本页的垃圾桶会卸载整个版本。

## 安装组件仍有三栏

- 「加载器」选原版或一个兼容的加载器和版本。NeoForge 是加载器之一。
- 「Mod」提供可选前置。Architectury API 给支持多种加载器的模组提供通用接口。Cloth Config 提供模组设置界面。只在目标模组需要时选装。
- 「光影」中的 Iris 是运行光影包的引擎。BSL 和 Complementary Reimagined 是不同光影包，选一个即可。安装清单会计入需要一起下载的组件，例如光影引擎及图形依赖。点清单可看具体文件。

## 构建与验证

- [应用源码 7c53cee](https://github.com/Cheems-gta/Cheems-Launcher/tree/7c53cee3ba037090f25c441e1f82794076b65c24) 的 [Android 构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49519348629)通过。84 项 Flutter 测试通过，覆盖新版排序、1.21.2 至 1.21.11 的 Fabric 组件清单，以及选择、停用、取消和确认卸载。另通过 Java 的 Mod 目录等检查。
- 版本号 1401。发布 APK 大小 308066779 字节，SHA-256 为 `710c21fb926233ffc4cea56f716675638d96dcd2ef5154e2db698d1ae1058ab6`。[签名证书](docs/cheems-38/checks/signed.txt)与 cheems.37.1 一致。[DEX 清单](docs/cheems-38/checks/inventory.txt)和[运行包检查](docs/cheems-38/checks/signed-check.txt)未发现指定的旧 FCL 运行标记。保留 HMCL 参数解析和[上游声明](host/notices)。
- [Android 37 模拟器测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49568963327)使用同一构建的 CI 签名包，部署前比较应用文件。发布版另行核验。
- 版本排序不改变游戏运行兼容性。1.21.6 至 1.21.11 有已知图形风险，26.2、26.3、26.4 仅可下载。此次没有验证全部版本进世界、ARM64 手机、微软登录、在线多人、连续启动十次或长时间游玩。

### 单个 Mod 卸载

Android API 37 x86_64 模拟器上使用测试文件模拟已装的 1.21 与 1.21.1，两边各有同名的 Fabric Mod。打开[设置](docs/cheems-38/settings.png)，[选 1.21.1](docs/cheems-38/versions.png)，[停用并重新启用](docs/cheems-38/manager.png)，第一次取消卸载，文件仍在。第二次[确认卸载](docs/cheems-38/confirm.png)后[该项消失](docs/cheems-38/removed.png)。文件系统确认目标已删除，另一个版本的同名文件、原游戏客户端、世界与光影测试文件仍在。

### 公开文件检查

[发布流程](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49569404819)再次验证构建来源、包名、签名、版本号和摘要。匿名下载公开 APK 返回 HTTP 200，逐字节对比通过。公开源码包提交为 7c53cee，更新清单由 338b274 提交，远端读取结果与发布文件匹配。

### 新版本列表与下载

空白安卓模拟器的[游戏下载页](docs/cheems-38/newest.png)首先显示 26.4。搜索 [1.21.](docs/cheems-38/later-releases.png) 看到 1.21.11、1.21.10 等版本，图形兼容提示仍在。进入 [1.21.11 安装页](docs/cheems-38/details.png)，加载器、Mod、光影三栏保留，下载并[校验游戏文件](docs/cheems-38/verified.png)通过。此项仅测试安装。

### 应用内升级

[公开版升级用例](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49569497654)从 GitHub 下载并校验 37.1，在干净的 Android 37 x86_64 模拟器中安装。通过[检查更新](docs/cheems-38/available.png)下载 cheems.38，系统安装器确认后版本为 1401。[升级后再次检查](docs/cheems-38/current.png)显示已是最新版本。应用 UID、存档、Mod、光影与配置合成文件均保留。卸载应用再重装不属于此路径。
