# Cheems 39.13 · 组件页回归

[界面实现 178fdf3](https://github.com/Cheems-gta/Cheems-Launcher/commit/178fdf33e5bbc6fc99e41b0f8cf275058383f99d) · [测试断言及构建 e722d01](https://github.com/Cheems-gta/Cheems-Launcher/commit/e722d01533e1b30761186243bd7f7b4de9aea63a)

[933 个版本页面测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50633536707)已通过。933 是版本目录条目数，包含快照和远古版本。首轮应用测试仍断言 Forge 显示旧提示，修改为核对实际 OptiFine 卡片和导入说明。再次执行 [Flutter 测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/50633728039)通过。

## 1.13 系列光影安装方式对照

[HMCL 的 OptiFine 安装流程](https://github.com/HMCL-dev/HMCL/blob/c5d204bb10c29da0a1f90621b559ebf9cf3207d0/HMCLCore/src/main/java/org/jackhuang/hmcl/download/optifine/OptiFineInstallTask.java#L155-L232)会先处理原版客户端与安装文件，再配置独立的 LaunchWrapper 启动入口。Cheems 39.13 只支持在指定版本的 Forge 中导入 OptiFine。下表仅记录在 Linux OpenJDK 21 下对[官网安装文件](https://optifine.net/downloads)所做的独立测试，未集成至 APK。

|游戏|OptiFine|安装文件 SHA-256|离线文件处理|
|---|---|---|---|
|1.13|E4|83861f3922012a7019e44d610386fe379a3e79ddd5b9b1a4ca9fbe96aab51e75|通过|
|1.13.1|E4|6395d60ff6839b4d51c34cfbdd039e9f087964a4d08218a7da28f2770738bd64|通过|
|1.13.2|G5|b23510a2df1f3dd6d94e22eab7e7b16c5e53f242396cb41ebeeedab56f57bb71|通过|

核对 Mojang 版本元数据和客户端摘要后，在临时目录运行发行方自带的 Patcher。三个输出均通过 ZIP 校验且包含 OptiFineTweaker 与 Shaders 类。1.13.2 首轮网络错误，重试后成功。未分发任何安装文件或生成的游戏内容。还需独立的实例隔离、依赖与启动参数配置，以及 Android 进世界渲染验证。

## 未解决

- [各正式版引擎覆盖表](../3912/Cheems-39.12-shaders.csv)仍适用。1.13 系列的光影包只能保存，不能通过此版本启用。
- 1.12.2 Forge 与个别模组的兼容性、状态 255 的实际原因仍待排查。本次不改 JVM。
- ARM64 手机、长时间游玩、保存重进与连续启动均待验证。
