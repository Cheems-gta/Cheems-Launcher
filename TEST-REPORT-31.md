# Cheems Launcher · cheems.31.1

[应用源码 dc9cd6383faae3a8fcbbb80f43f74d65beec3587](https://github.com/Cheems-gta/Cheems-Launcher/commit/dc9cd6383faae3a8fcbbb80f43f74d65beec3587) · [构建与签名检查](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49081815084) · [APK 及对应源码包](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49081815084/artifacts/16662932286)

开发包 win.cheems.launcher.autonomous.v31，内部版本 1389。与 cheems.30 并存，存档、按键和模组不会跨包自动迁移。请保留旧版应用与数据。APK SHA-256 为 `d3b6afdea12b735304f85531e6c47aa054020989e54704dc1db9e4355831c6d1`。

## 触控

- cheems.30 扩展布局仍有滚轮换格键。新版两种预设都已移除这两个键。加载旧预设时恢复经典布局，识别到自定义布局时只清理原换格绑定。左下摇杆和按住疾跑保持原位置。
- 玩家在世界中直接点选或横滑底部九格。按下时在九格之外的手势保留原用途。背包、选世界和菜单不拦截九格区域。按游戏帧尺寸、GUI 缩放、Unicode 字体设置换算，支持默认数字键和改绑的字母、数字。鼠标或组合键改绑仍待适配。
- [HotbarCheck](host/test/HotbarCheck.java) 覆盖九格、边界、不同视口与渲染尺寸和键位重映射。虚拟按键由 Cheems 的 GameControls 处理。

## 构建与依赖

- [cheems.31 加载器阶段 11a9d98](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49080823364) 和 31.1 均构建成功。31.1 通过 62 项 Flutter 测试、7 组 Java 检查、签名、Cheems 图标和清单检查。解压后重新校验 APK 摘要及源码归档提交。
- 复核 1047 个 DEX 类和 arm64-v8a、x86_64 各 284 项运行归档，未检出检查脚本列出的 FCL 运行模块标记。仍保留旧布局 JSON 导入和仓库内历史对照源码。静态检查无法证明每行第三方代码的来源。
- 保留 6 个 HMCL 类的启动参数子集、OpenJDK 21、GLFW、LWJGL、MobileGlues 以及可选的 Mesa Zink 等开源组件，详见 [来源和许可](README.md#许可)。应用继续保留堆指针标签兼容选项，会降低系统检测部分原生内存错误的能力。
- 本地 Mod 可停用、重新启用和卸载。切换原版使用该版本独立存档和目录，不删除加载器实例。管理光影可操作 ZIP 与配置，内置六组依赖清单，覆盖 1.19.2、1.20.1、1.21.1 的部分组合。安装依赖成功不保证着色器编译成功。

## Android 验证

Android API 37 x86_64 模拟器，4 KiB 页。预置经校验的游戏文件，应用内创建本地玩家。加载器通过应用准备，ProjectE JAR 经摘要校验后预置，未覆盖从下载中心点击下载 ProjectE 的完整路径。进入游戏前开启飞行模式。

[第一轮 fd2f279](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49080910700) 确认 Forge 的两个版本能带 ProjectE 进入世界，但保存脚本点击到 Mods，NeoForge 脚本点到多人提示。1.21.8 进程可退出，截图却缺失菜单。后续按实际菜单位置复测，并单独核对画面。

[31.1 测试 42533ee](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49081922832) · [调整 Forge 系列菜单坐标后复测 1d593ff](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49082354377)

- 1.21.1 普通世界中点按第 5 格、滑向第 9 格、点回第 1 格，三次截图选框位置均正确。打开背包、返回游戏及保存成功。独立回归确认保存后重进同一世界。
- Fabric 导入、停用、启用后进入世界并保存，Quilt 进入世界并保存。校正测试坐标后，三个 ProjectE 组合均通过创建世界、保存与退出。
- Iris 安装与开关成功，进入世界未通过。22 张版本截图中，1.19 系列、1.20.1 到 1.20.6、1.21 到 1.21.5 可见正常主菜单。1.21.6 到 1.21.10 画面异常。1.20 与 1.21.11 同组任务超时，未计入通过。
- ARM64 实机、原手机 SIGABRT、正版登录、联网游玩、30 分钟与本版十连启均待验证。
