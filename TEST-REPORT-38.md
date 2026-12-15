# Cheems Launcher · cheems.38.2

[下载 APK](https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-38.2/Cheems-Launcher-cheems.38.2.apk) · [发布页和对应源码](https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-38.2)

### 安装组件

1. 打开「版本 → 游戏下载」，选择游戏版本，进入「安装组件 → 加载器」。
2. 「Mod 加载器」选原版、Fabric、Quilt、Forge 或 NeoForge。点卡片可选择对应版本。只装加载器可跳过前置 Mod 和光影。
3. 「光影加载器」可单独添加 Iris 或 Oculus。按游戏版本和 Mod 加载器筛选，尚未选平台时先选兼容组合。1.21.1 NeoForge 支持 Iris，1.20.1 Forge 支持 Oculus。1.21.1 Forge 暂无自动安装的光影加载器。
4. 左侧「Mod」选前置组件，「光影」选 BSL 等光影包。直接选光影包会自动添加所需的光影加载器和依赖。「不添加光影」只清除本次光影选择，已安装的文件保持原样。

| Mod 加载器 | 光影加载器 | 光影包 |
| --- | --- | --- |
| ![Mod 加载器](docs/cheems-38/382/loaders.png) | ![光影加载器](docs/cheems-38/382/engine-only.png) | ![光影包](docs/cheems-38/382/shaders.png) |

在 1.21.1 上选择 Fabric 0.18.6 后切换到光影加载器，单独选择 Iris，再选择 BSL。[安装清单](docs/cheems-38/382/file-summary.png)显示 Fabric API、Sodium、Iris 和 BSL。完成安装后检查了 Iris JAR、BSL ZIP、启用配置和游戏日志，实际到达主菜单并退出。未验证 BSL 在世界中的渲染效果。

在「设置 → 管理与卸载 Mod」可以按游戏版本[单独卸载](docs/cheems-38/382/uninstall.png)。测试覆盖停用、启用、取消和确认。确认删除 1.21.1 的测试文件后，另一版本的同名 Mod、光影与存档均保留。

### 构建与验证范围

[应用提交 71afbd7](https://github.com/Cheems-gta/Cheems-Launcher/tree/71afbd7a20f63e6409ebfe6df5ae54145b822668) 的 [构建和 85 项 Flutter 测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49574318555)通过。覆盖加载器分类、选择平台版本、单独选 Iris、添加 BSL、返回和取消光影。版本号 1403，308070875 字节。SHA-256 为 `1a2f982735a1265d66f39e824bd672507af5b83166b3cab6f7f16339f3fa6b32`。

[签名证书](docs/cheems-38/382/signed.txt)与 cheems.38 一致。[DEX](docs/cheems-38/382/inventory.txt)及[嵌套运行包](docs/cheems-38/382/signed-check.txt)未发现检测范围内的旧 FCL 运行标记，保留 HMCL 的启动参数处理。对比 cheems.38.1 和 cheems.38.2 的签名包，classes.dex 和四套 Android 运行包递归解压后的各文件内容一致。Flutter 界面有变化。

[Android 37 x86_64 模拟器回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49574639481)单独记录。ARM64 手机持续黑屏是否解决仍待验证。

1.21.1 的四组加载器在启动前、主菜单都检查了 mods 目录。未安装额外 JAR，飞行模式下使用本地档案，均到达主菜单、显示按键、创建世界并进入游戏。检查了日志中的加入世界与维度保存完成记录，确认存在 level.dat，随后正常退出。

| Fabric 0.19.5 | Quilt 0.29.2 | Forge 52.1.19 | NeoForge 21.1.268 |
| --- | --- | --- | --- |
| ![Fabric](docs/cheems-38/382/barefabric.png) | ![Quilt](docs/cheems-38/382/quilt.png) | ![Forge](docs/cheems-38/382/bareforge.png) | ![NeoForge](docs/cheems-38/382/neoforge.png) |

从空白实例内下载的两组默认加载器 [Forge 52.1.20](docs/cheems-38/382/default-forge.png) 和 [NeoForge 21.1.172](docs/cheems-38/382/default-neoforge.png) 也通过了无额外 Mod 启动、主菜单和退出测试。[NeoForge 启动提示](docs/cheems-38/382/wait.png)展示了替代纯黑等待界面的阶段信息。

另一个 NeoForge 21.1.268 实例先安装 Cloth Config，再通过设置[移除最后一个 Mod](docs/cheems-38/382/empty-after-removal.png)。实际进入世界后，测试角色前行时从高处掉落，测试脚本未能打开暂停菜单。该次测试失败，不能算作保存成功。

### GitHub 公开安装包复测

[复测记录](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49577870224)使用 GitHub Release 的 APK，先校验 SHA-256，两个独立模拟器用例均通过。测试脚本提交 [44985ec](https://github.com/Cheems-gta/Cheems-Launcher/tree/44985ec6977f79bdf3f770f7e7d82a6f10526b92)。

- 1.21.1 + NeoForge 21.1.268 从设置[卸载最后一个 Mod](docs/cheems-38/382/retest-empty-list.png)后，加载器仍保持选中，外加 JAR 为零。[创建并进入世界](docs/cheems-38/382/retest-joined-1.png)后原地转动视角，打开暂停菜单，[保存并返回主菜单](docs/cheems-38/382/retest-saved-1.png)。日志确认维度已保存，实例中存在 level.dat，随后[退出到 Cheems](docs/cheems-38/382/retest-quit-1.png)。
- 1.20.1 + Forge 47.4.0 在「光影加载器」中[只选 Oculus](docs/cheems-38/382/oculus-only.png)。[清单](docs/cheems-38/382/oculus-summary.png)和磁盘检查确认安装了 Oculus 1.8.0 与 Embeddium 0.3.31，未加入光影包。成功[到达主菜单](docs/cheems-38/382/oculus-title.png)并正常退出。未验证世界内光影效果。

### 公开包与升级

[发布检查](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49576410637)通过。GitHub 直链匿名下载返回 HTTP 200，APK 和源码包与本地逐字节一致，源码提交为 71afbd7。更新清单提交 687b8de，远程清单比对通过。

[应用内升级测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49576632978)从 GitHub 下载 cheems.38，通过设置中的[检查更新](docs/cheems-38/382/available.png)和 Android 安装器升级，复查[当前版本](docs/cheems-38/382/current.png)确认为 cheems.38.2。应用 UID 和私有目录中的存档、Mod、光影、配置测试文件保留。卸载后重装无法通过这一机制恢复私有文件。

## 运行层对照 · cheems.38.1（内部测试）

### 空 Mod 启动与等待画面

在「版本 → 游戏下载」选择 1.21.1，选加载器及其版本。首次安装点「下载游戏」，已有游戏本体时点「安装加载器」，无需再选 Mod 或光影。下载后回到「已安装」选择版本，检查首页显示的加载器名称，再点「开始游戏」。想卸掉最后一个 Mod 时，在「设置 → 管理与卸载 Mod」确认文件所属的实例后单独卸载。不要点版本页的垃圾桶。

[cheems.38 对照测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49570535862)在四个加载器上都观察到了启动时[黑底上只显示按键](docs/cheems-38/381/old-wait.png)，之后都到达主菜单。NeoForge 21.1.268 装与不装 Cloth Config 两组均可启动。卸载后返回主页的自动化步骤因弹窗动画期间点按过早而失败，已修改脚本等待设置页出现。未能复现用户手机上持续黑屏的情况。

- 启动前确认实例有可用的 `mods` 目录，允许空目录，不创建占位文件。
- 加载器启动时先从准备线程解绑 EGL 上下文，让游戏的渲染线程接管。出现 Java 入口异常时，在等待 JVM 线程退出前通知界面。
- 等待时显示加载器、当前步骤和秒数。按系统返回键可查看状态，等待超过 60 秒也可以点提示。可继续等待或停止返回，不会自动关闭游戏。
- 两次成功交换缓冲区后才显示按键。成功交换无法判断游戏画面是否全黑。若按键出现后仍无画面，仍需排查渲染和设备兼容性。可在「设置 → 图形设置 · 1.21.1 → 兼容模式」降低分辨率。

### 构建检查

[应用提交 3cb7779](https://github.com/Cheems-gta/Cheems-Launcher/tree/3cb77794be801054f9f9c51dbc240e702d21d309) 的 [Android 构建和 84 项 Flutter 测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49571340235)通过。版本号 1402，大小 308070875 字节。APK SHA-256 为 `0f83827890f70138066f49426987ccc5b94c22117ca6e0bd5cdfd70fbc8f65bd`。与上一版使用[同一签名证书](docs/cheems-38/381/signed.txt)。[DEX 清单](docs/cheems-38/381/inventory.txt)和[运行包检查](docs/cheems-38/381/signed-check.txt)未发现检查项中的旧 FCL 标记，保留 HMCL 参数解析与[上游声明](host/notices)。

### 1.21.1 验证记录

以下测试使用 Android API 37 x86_64 模拟器及同一构建的 CI 签名包。ARM64 实机、持续黑屏是否消失、微软登录、联机、十次冷启动和 30 分钟游玩均待验证。

[启动测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49572228625)在 Fabric 0.19.5、Quilt 0.29.2、Forge 52.1.19、NeoForge 21.1.268 四组实例启动前后检查到 0 个外加 JAR。均能到达主菜单，按键可见并能正常退出。[等待时的提示](docs/cheems-38/381/wait.png)持续到开始提交画面。加载器内置组件仍可能被游戏计入 Mods 数量。

NeoForge 对照组安装 Cloth Config 15.0.166 后启动成功。另一组通过设置[卸载最后一个 Mod](docs/cheems-38/381/last-removed.png)，仍使用同一加载器[进入主菜单](docs/cheems-38/381/after-removal.png)。原版单人对照也能创建和保存世界。默认 NeoForge 的预下载在运行器上收到 HTTP 304，该组未执行游戏测试。

[独立的四组单人回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49572479533)均从游戏内创建世界，检查加入游戏的日志，触屏移动视角，暂停保存，确认维度保存完成、存在 level.dat 并正常退出。以下为进世界时的原始截图。

| Fabric 0.19.5 | Quilt 0.29.2 | Forge 52.1.19 | NeoForge 21.1.268 |
| --- | --- | --- | --- |
| ![Fabric](docs/cheems-38/381/barefabric.png) | ![Quilt](docs/cheems-38/381/quilt.png) | ![Forge](docs/cheems-38/381/bareforge.png) | ![NeoForge](docs/cheems-38/381/neoforge.png) |

[从空白实例重新下载](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49573815528)分别选择 NeoForge 21.1.172、Forge 52.1.20 并通过应用内的「下载游戏」按钮获取游戏和加载器。启动前后都没有外加 Mod，两组均到达主菜单并退出。此前[测试脚本](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49572612094)使用了仅已有游戏时才显示的「安装加载器」按钮，已修正。

## Cheems Launcher · cheems.38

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
