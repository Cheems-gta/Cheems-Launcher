# Cheems 29 和 29.1 运行记录

## ARM64 原生退出

Android 37 报告 SIGABRT、堆指针标签被截断，栈内有 libc 和 libjvm。现有帧不足以确定是哪条指令改变了指针。没有证据表明 1536 MiB 堆上限或 4 KiB 内存页引起此次中止。保留 JRE、渲染器、内存策略与系统崩溃记录，诊断增加游戏版本和加载器。合成 tombstone 测试覆盖终止分类、三个相对偏移及路径和地址脱敏。

对照 [FCL](https://github.com/FCL-Team/FoldCraftLauncher/blob/5b503c050b011566ab5d5f9357300365dfcd3874/FCL/src/main/AndroidManifest.xml#L35)、[PojavLauncher](https://github.com/PojavLauncherTeam/PojavLauncher/blob/b12ad048157b3aa255d078c235dd4571e1900309/app_pojavlauncher/src/main/AndroidManifest.xml#L27)、[Amethyst](https://github.com/AngelAuraMC/Amethyst-Android/blob/9423d6054115767b56de7ed0b83ed18fc1eba3c2/app_pojavlauncher/src/main/AndroidManifest.xml#L32) 及 cheems.24，使用 [Android 的临时兼容选项](https://source.android.com/docs/security/test/tagged-pointers) `android:allowNativeHeapPointerTagging="false"`。它对整个应用生效，降低原生内存错误的检测能力。后续需定位原生组件并测试恢复默认标记。不能据此推断所有原生退出已经解决。

## 阶段记录

| 版本 | 应用提交 | 构建 | Android 回归 |
| --- | --- | --- | --- |
| 28.1 | d097d694dfd969419d5a0216b0ca5e63badec9d2 | 旧包未声明堆指针兼容选项 | 作为对照 |
| 29 | 6449f26c2b471b428d49237cca91c34744d46f10 | [通过](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49053150928) | [ebb94cd](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49053270043) 的 6 项 x86_64 测试通过，ARM64 未通过 |
| 29.1 | 00c805b508062f3eccb4479aacf64252a32c0e4e | [签名 APK 和对应源码](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49053484720/artifacts/16650536772) | [d7aedab](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49053667648) 的 7 项 x86_64 测试通过，ARM64 未通过 |

29.1 的 APK SHA-256 为 `77443c773e1a0d2b4684700bed4d2390bf380324e7da099226e9f108512b650a`。61 项 Flutter 测试、6 组 Java 检查通过。源清单和签名 APK 合并清单均验证了兼容选项及非导出的 `:game` 进程。旧清单缺少该选项，反向测试按预期拒绝。28.1 和 29.1 的 ARM64 libjvm.so 摘要一致。

复查 Cheems 山形图标、1041 个 DEX 类定义、两套各 278 项的运行包，未检出脚本列出的 FCL 运行模块标记。保留 HMCL 参数子集和许可声明。历史对照文件及可选 JSON 布局导入仍在源码中。检查标记不能证明全部第三方代码的来源。

## 29.1 普通单人测试

触控依据 [Cheems 自有原型](https://github.com/Cheems-gta/Cheems-Launcher/blob/6d250be4baa6ad06d4914009dfdfa6f368bb042d/app/src/main/java/win/cheems/independent/TouchActivity.java#L36-L48) 恢复左下摇杆和八个按键，无需其他启动器。以下结果来自 Android API 37 x86_64 模拟器、4 KiB 内存页、Minecraft 1.21.1。

- [从空安装下载](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49053667648/job/150888395630) 后断网创建本地档案、进入普通生存世界、保存退出。其余测试预置校验过的游戏文件。
- [存档回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49053667648/job/150888395493) 重启后通过缩略图再次进入同一存档并保存。
- [键盘和触控](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49053667648/job/150888395447) 输入的 Cheems 出现在存档 New WorldCheems 中。检查背包、摇杆、转向、暂停及疾跑按压与释放画面。未测实际疾跑速度。
- [Fabric](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49053667648/job/150888395474) 通过文件选择器导入 Fabric API 0.116.5+1.21.1，确认 Fabric Loader 0.16.14、API 及 Indigo 加载，进入并保存普通世界。
- [十次启动](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49053667648/job/150888395198) 逐次进入主菜单，退出游戏并返回 Cheems。多人入口打开警告页，Realms 提示缺少有效会话，没有尝试连接服务器。

[ARM64 模拟器](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/49053667648/job/150888395536) 在 Android 开机时超时，未运行到 APK，整组工作流显示失败。原机闪退、实际微软登录、联机和 30 分钟实机游玩均待验证。选世界时摇杆挡住部分按钮，下一版需验证直接点击该区域。
