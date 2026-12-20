# Cheems 39.14 · 本地 Mod 导入回归

[应用 503610b](https://github.com/Cheems-gta/Cheems-Launcher/commit/503610bd71ec4bc8a440e0fb945df655b2c1a6d8) · [构建及 107 项 Flutter 测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50636200909) · [签名包升级 a9806bd](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50637201541) · [系统选择器及游戏测试 ee411b3](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50637203347)

Android 37 x86_64 模拟器，每组清空测试设备的应用数据，用系统文件选择器从 Downloads 导入。每组含一份自制测试模组，另列同时选择的公开组件。检查落盘 SHA-256、临时文件清理、测试模组初始化标记和菜单截图。初始化标记仅代表测试模组，未逐项验证其他组件的全部功能。

|游戏|加载器|一同导入的公开组件|写入、标记、主菜单|创建世界|
|---|---|---|---|---|
|1.21.1|Fabric 0.16.14|fabric-api-0.116.5+1.21.1.jar|[通过](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50637203347/job/156249020498)|未测|
|1.20.1|Forge 47.4.0|cloth-config-11.1.165-forge.jar|[通过](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50637203347/job/156249020750)|未测|
|1.21.1|NeoForge 21.1.172|cloth-config-15.0.166-neoforge.jar|[通过](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50637203347/job/156249020751)|未测|
|1.20.1|Quilt 0.28.1|fabric-api-0.92.13+1.20.1.jar|[通过](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50637203347/job/156249020936)|未测|
|1.12.2|Forge 14.23.5.2860|只导入测试模组|[通过](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50637203347/job/156249020817)|失败，EnumHelper 异常|
|1.12.2|Legacy Fabric 0.16.14|legacy-fabric-api-1.13.5.jar|[通过](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50637203347/job/156249020861)|未测|

1.21.1 Fabric 的测试模组声明依赖 Fabric API。多选后一起通过校验。损坏文件被拦截，原先两份文件保留。另测了取消、重复内容、重复 ID、停用和启用。1.20.1 Forge 的日志未单独确认 Cloth Config 的初始化。6 组中有 1 组在建世界时失败，整体运行验收未通过。

1.12.2 Forge 14.23.5.2860 在创建世界时仍会退出。崩溃报告为 DimensionManager 初始化触发 EnumHelper.newConstructorAccessor 空引用，新版弹窗已能识别。未验证用户手机、所有第三方组合、30 分钟游玩、10 次启动及存档重进。1.13 Ornithe 的组件下载问题仍待解决。

APK SHA-256 为 `2c3b2e4830ae26e561d089de51886c6dac1329123cc6bdefa64ce74c7fc3eaa2`。
