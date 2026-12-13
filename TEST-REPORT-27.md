# Cheems Launcher · cheems.27 测试记录

[应用 69a3a47](https://github.com/Cheems-gta/Cheems-Launcher/commit/69a3a47b4c42750487e6589eb6a07f116976468e) · [构建和签名](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49046304884) · [Android 脚本 0059f0e](https://github.com/Cheems-gta/Cheems-Launcher/commit/0059f0e68d5f01c5f4f85ae2b10a10f006084911) · [Android 测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49046447399)

## 从 .26.2 到 .27

- 侧栏「版本」保留「已安装」与「游戏下载」。首页底部保留「版本」和「开始游戏」。侧栏「下载中心」只有 Mod、光影两类，移除重复的游戏下载入口和整合包标签。「管理 Mod」「导入文件」和首页「本地 Mod」仍可使用。
- 光影版本页的按钮此前禁用。现在可从 Modrinth 下载 ZIP，校验大小和 SHA-512 后写入对应版本的 Fabric 或 Quilt 实例的 shaderpacks 文件夹。不会解压或覆盖不同内容的同名包，不自动切换加载器。仍需另装兼容的光影模组，在游戏里启用。下载成功不能证明驱动兼容。
- 本地昵称无需微软账号。之前在启动按钮内只显示底部提示就返回。现在首页直接标明待验证状态，首次启动可取消或选择「验证并继续」。验证通过后按所选昵称切到已授权离线档案，保留正版玩家 ID 并接着检查文件。此入口不自动选择官方试玩。没有修改微软、Xbox 和 Minecraft 服务端验证流程。
- 测试包名 win.cheems.launcher.autonomous.v27。CI 开发签名会变化，采用并存安装，旧应用的私有存档、游戏文件和授权不会自动迁移。请保留旧应用。切换离线游玩使用「离线登录」，「退出账号」会清除本应用的授权缓存。

## 离线档案的区别

| 启动器 | 源码行为 |
| --- | --- |
| [FCL 5b503c0](https://github.com/FCL-Team/FoldCraftLauncher/blob/5b503c050b011566ab5d5f9357300365dfcd3874/FCL/src/main/java/com/tungsten/fcl/ui/account/AccountUI.java#L66-L74) | 离线账号和微软账号分别创建。[离线工厂](https://github.com/FCL-Team/FoldCraftLauncher/blob/5b503c050b011566ab5d5f9357300365dfcd3874/FCL/src/main/java/com/tungsten/fclcore/auth/offline/OfflineAccountFactory.java#L49-L78) 默认按昵称生成稳定的玩家 ID，[离线账号](https://github.com/FCL-Team/FoldCraftLauncher/blob/5b503c050b011566ab5d5f9357300365dfcd3874/FCL/src/main/java/com/tungsten/fclcore/auth/offline/OfflineAccount.java#L105-L110) 向游戏提供本地身份。 |
| [HMCL 2ab99eb](https://github.com/HMCL-dev/HMCL/blob/2ab99ebefb6b9ea40d9cbc021f3f0fa75747d19f/HMCL/src/main/java/org/jackhuang/hmcl/ui/account/AccountListPage.java#L37-L56) | 同样有[独立离线账号](https://github.com/HMCL-dev/HMCL/blob/2ab99ebefb6b9ea40d9cbc021f3f0fa75747d19f/HMCLCore/src/main/java/org/jackhuang/hmcl/auth/offline/OfflineAccount.java#L171-L184)。创建入口受地区、配置及[账号记录](https://github.com/HMCL-dev/HMCL/blob/2ab99ebefb6b9ea40d9cbc021f3f0fa75747d19f/HMCL/src/main/java/org/jackhuang/hmcl/setting/Accounts.java#L331-L356)影响。 |
| [Cheems 69a3a47](https://github.com/Cheems-gta/Cheems-Launcher/blob/69a3a47b4c42750487e6589eb6a07f116976468e/cheems_ui/lib/start_game_button.dart#L105-L140) | 昵称可独立建档和管理内容。完整离线单人要求本应用验证过 Java 版所有权。授权缓存存在时可以断网启动，游戏与加载器文件需已备齐。手动选择官方试玩时才进入限时模式。 |

本地玩家 ID 用于区分存档中的玩家，不赋予购买记录或正版多人会话。Cheems 保留 HMCL 的启动参数子集，未接入 FCL 或 HMCL 的账号实现。

## 交付包检查

[GitHub 构建产物](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49046304884/artifacts/16647468379) 包含安装包、许可和源码。Android 8 及以上，arm64-v8a、x86_64，版本号 1382。源代码归档中的提交与构建一致。

- APK SHA-256 为 `87270213af06890c95ff29453f6f7e1cd7e88046c5ecdff61707d5145a513281`，与 CI 输出一致。
- 60 项 Flutter 测试、6 组 Java 测试和 ICU 检查通过。覆盖取消确认、本地档案恢复、版本搜索、Mod 与光影分类、光影实例隔离和同名冲突。
- 签名和绿色山峰图标检查通过。已复核两套各 278 项的运行包，未检出已知 FCL 运行模块标记。DEX 中 com/tungsten/fcl、com/mio 和旧 app_runtime 均为 0。保留 HMCL 参数类、FCL 按键 JSON 格式兼容及仓库中的历史对照文件。

## Android 37 模拟器

测试设备为 x86_64，4 KiB 内存页，1280×720。游戏验证手动选择官方试玩。除专门测试游戏下载的场景外，游戏测试预置已校验的游戏资源，并跳过游戏首次辅助功能向导。

- 飞行模式下创建本地档案、重启恢复、点击开始、取消验证、保留昵称、系统文件选择器导入 Fabric API 均通过。取消时未启动游戏或自动打开网页。真实微软账号验证成功后继续启动的路径待实测。
- 下载中心实测只显示 Mod、光影，未显示游戏下载或整合包。选择 Photon Shaders v1.4，确认 photon_v1.4.zip 写入 1.21.1 Fabric 的光影包目录，Quilt 目录未写入。未安装或测试 Iris 渲染。
- 1.21.1 Fabric 0.16.14 联网准备后断网导入 Fabric API 0.116.5+1.21.1。官方试玩日志确认加载该模组、注册 Indigo、进入世界、保存并返回。断网卸载通过。
- 1.20.1 从未安装状态经「版本」页搜索、下载和校验成功，无需微软登录。断网后手动选择官方试玩，进入主菜单并正常退出。
- 1.21.1 原版断网进入同一个试玩世界两次，两次均触发移动、转向、暂停操作并保存退出。两轮日志均出现进入世界和保存完成记录。

五组任务均通过同一份 APK 的 SHA-256 校验。证据包中 android 保存各场景截图，ci 保存日志摘录，设备日志首行链接到原始任务。shader 为光影下载，import 为离线档案，download 为应用内下载，fabric 为加载器，world 为原版存取世界。

## 尚待验证

真实微软登录及 XSTS 服务返回、授权后的离线完整单人、多人、蓝色文字、ARM64 真机状态 6、16 KiB 内存页、连续运行 30 分钟和连续启动 10 次均未验证。上版 1.21.6 至 1.21.11 的图形或连接问题仍待处理。本次未重测全部原版和 Quilt 游戏启动。Forge、NeoForge、ProjectE 仍未接入。
