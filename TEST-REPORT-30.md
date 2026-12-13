# Cheems Launcher · cheems.30

[应用 f8ac7552d702ebc1da1eaf6fb25a3e3cb1d0d530](https://github.com/Cheems-gta/Cheems-Launcher/commit/f8ac7552d702ebc1da1eaf6fb25a3e3cb1d0d530) · [构建与对应源码](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49076597563/artifacts/16660388565) · [测试脚本 6e4f2a77390cedaf8d9b4640a8c7bdde955fa59d](https://github.com/Cheems-gta/Cheems-Launcher/commit/6e4f2a77390cedaf8d9b4640a8c7bdde955fa59d) · [Android 回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49076658640)

## 菜单和触控

29.1 的左摇杆会拦截「进入所选世界」按钮左侧的触摸，右下角按键也会挡住「返回」。30 由 GLFW 在游戏线程发布鼠标捕获状态。Android 只读取这个状态，无需识别菜单文字。进入菜单时收起摇杆与游戏按键，并释放相应绑定。经典布局保留 Esc、键盘和右上「按键」开关。玩家可以临时展开控件，回到世界自动恢复布局。

按键位置取自 [Cheems 自有原型](https://github.com/Cheems-gta/Cheems-Launcher/blob/6d250be4baa6ad06d4914009dfdfa6f368bb042d/app/src/main/java/win/cheems/independent/TouchActivity.java#L36-L48)。已有布局优先。可在「设置 → 虚拟按键编辑器」恢复经典布局或切换扩展布局，保存后下次启动生效。

## APK 验证

- 内部版本 1387，包名 `win.cheems.launcher.autonomous.v30`。CI 使用开发证书，可与 29.1 并存。不同包的存档不会自动迁移，保留原应用与数据。
- SHA-256 为 `7f86bee9faaeaa8d69333ff79f8a1de7d570386997125e9e616c8c74cfa2dfe6`。61 项 Flutter 测试、6 组 Java 检查、签名和 Cheems 图标检查通过。已复核合并清单、非导出游戏进程及双架构 ELF 的 JVM、游戏启动、触控和鼠标捕获接口。
- 1042 个 DEX 类定义和两个各 278 项的运行归档中未检出脚本列出的 FCL 运行模块标记。保留 HMCL 参数子集、第三方许可证和可选旧布局 JSON 导入。历史对照源码不参与该包构建。按标记检查无法证明所有第三方代码的来源。

## 运行验证

Android API 37 x86_64 模拟器，内存页 4096 字节，Minecraft Java 1.21.1。除首次下载流程外，各项预置已校验的客户端文件，运行时切至飞行模式。测试结果只适用于本次构建和对应环境。

| 检查 | 证据与范围 |
| --- | --- |
| [按键、输入与背包](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49076658640/job/150962129657) | 确认菜单默认收起、手动展开和再收起。用键盘写入 Cheems，存档名为 New WorldCheems。进世界后摇杆及六个动作键出现，打开背包后隐藏，关闭后恢复。保存了疾跑按住与释放画面。 |
| [保存并重进](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49076658640/job/150962129917) | 创建普通世界、移动、转向、暂停、保存退出。重启后直接点击原被摇杆覆盖的「进入所选世界」左侧（1280 × 720 下的 238, 592），再次进入、保存同一路径并正常返回 Cheems。 |
| [Fabric](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49076658640/job/150962129916) | 文件选择器导入 Fabric API 0.116.5+1.21.1，核对 Loader 0.16.14 及 Indigo 加载日志，进入普通世界并保存退出。 |
| [多人入口](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49076658640/job/150962129876) 和 [Realms](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49076658640/job/150962129923) | 断网时可点击。分别打开第三方联机提示与无有效会话提示。未连接服务器。 |
| [全新安装](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49076658640/job/150962129905) | 从应用内下载 1.21.1，断网后点开始游戏，首次创建本地玩家，进入普通世界，保存并退出。 |
| [连续十次启动](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49076658640/job/150962129914) | 10/10 进入普通主菜单并正常返回启动器。逐次核对游戏日志、游戏进程退出和启动器恢复，启动之间重启应用。 |

## 仍需实机验证

[29 和 29.1](TEST-REPORT-29.md) 的 ARM64 模拟器均未完成 Android 系统开机。30 未重复该环境，ARM64 仅检查包内容和原生接口。保留 `allowNativeHeapPointerTagging="false"` 应用级兼容选项。[Android 17 系统源码](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/android17-release/core/java/com/android/internal/os/Zygote.java#1355) 在默认配置下读取该值，显式内存标记模式等设置可能优先。此项降低部分原生内存错误检测能力，未定位到具体截断指针的指令。

待验证项包括原手机上的 SIGABRT、连续游玩 30 分钟、多人实际连接、微软真人账号登录、组合触控时的疾跑速度、中文输入法及其他游戏版本。启动十次仅检查进出游戏主菜单。
