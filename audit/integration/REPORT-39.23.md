# Cheems Launcher 39.23 第三方整合测试报告

构建基线为 39.22 的 d37dddb 和核查节点 e4edcb1。测试包来自 [645b7e2](https://github.com/Cheems-gta/Cheems-Launcher/tree/645b7e20d1aa75dcc2605929458ee54aa0c94305)，版本号 1427。保留包名、存档目录和签名。本轮不改首页更新源，不强制升级。

## 修改与回退点

|阶段|提交|变动与验证边界|
|---|---|---|
|01 选型|d5aac97|复核 Notion、40 个分支和统计表。README.md 记录取舍，repos.json 记录 16 个仓库的版本、来源和许可标识。|
|02 运行|78f8101|按已启用组件、游戏版本、Vulkan 能力及兼容设置选择现有图形路径。后端决策测试已过。保留单一 JVM 和窗口系统。HMCL 仅复用参数类，完整 HMCLCore 安装、认证、实例管理和 Java 8、17 未接入。|
|03 输入|3622450|接入原版 TouchController 客户端、布局和源码许可，游戏 Mod 握手后接管。保留本地输入、旧布局和 FCL JSON 导入。未实现完整第三方编辑器、分组和每种 FCL 控件。按键失控是否消失待实机。|
|04 安装页|98f9c70、debd772、34c6cb1|保留加载器、前置 Mod、光影三栏。移除普通资源入口和光影包卡片，保留下载中心。覆盖 1.13 从 Ornithe 切回原版后选择 OptiFine 的限制。|
|05 加载器|f3c788c|1.21.1 NeoForge 增加可选 NeOculus 与 Embeddium 组合。核对文件内依赖及互斥。详见 ENGINES.md。|
|06 优化|f9b087b|仅开放空白 1.21.1 Fabric、Java 21、默认或 0.16.14、0.18.4、0.20.1。用户可单独启用或恢复。用 Fabric 启动参数传递已校验文件，有现存 Mod 文件时跳过。未测帧率与内存收益。|
|07 兼容|c7695a0|增加 Fabric Java 主版本及双向显式冲突检查，核对 Modrinth 依赖身份。导入失败保留已有文件。未启用通用跨加载器转换。|
|08 联机|e4ac75a|完成依赖边界核对，详见 NETWORK.md。Making 为独立仓库，未变更网络服务。房间互通未验收。|
|09 基岩|40cb1d2|评估桌面平台限制，详见 BEDROCK.md。未接入基岩版运行时。|
|10 验收|645b7e2|检查发布包、运行库、授权文件与 DEX。逐项结果见下。|

回退时按依赖倒序仅撤销故障组件，重新执行对应测试和 APK 检查，以同签名、更高版本号覆盖。保留实例、存档、原按键配置和用户选择。避免卸载或清空应用数据。

## 测试记录

- [构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51975499542) 通过 128 项 Flutter 测试和 Android 宿主侧 Java 检查。检查 arm64-v8a 与 x86_64 的 Java 21、25，确认官方触控类、许可与源码随包。已查的 DEX、文件名和嵌套运行包未命中 FCL 宿主特征。FCL 布局格式兼容仍保留。
- [触控协议](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51937833676) 在 Android 37 模拟器使用官方客户端和测试端，覆盖 12 条消息、触点序号变化、归一化坐标、取消、重置与断连。只验证客户端协议。游戏侧 TouchController 未捆绑，未实测与游戏共同运行。
- [逐项清单与缓存](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51975671864) 覆盖 105 个版本、17 种加载器，共 461 条目标、99 条调查。382 条有发行证据，其中 381 条 L1、1 条 L2，另有 178 条 L0。280 条存在选择或导入路径。31 组 Ornithe、7 组 Quilt、4 组 Legacy Fabric 下载真实依赖后禁网复读通过。未将依赖复检提升为整套安装成功。
- ReleaseIdentityCheck.java 用 artifacts.sha256 对应的未改动 JAR 验证三个加载器的 TouchController 描述符、停用状态，以及 NeOculus 和 Embeddium 两文件导入与识别。测试不执行 JAR 内代码，不代表渲染通过。
- [布局与优化补测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51976665818) 通过。Flutter 组件测试从旧布局开始，双击、缩放、连续拖动、保存、复制和粘贴后核对位置、尺寸和旧配置。首次单次位移没有越过识别后的更新阶段，改用持续 500 毫秒的拖动后通过，极短拖动待实机确认。另以两份真实文件测双开、只开一项，以及一字节受损时跳过。
- [签名及安装](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51976728763) 在 Android 37 x86_64 模拟器上通过全新安装、39.22 覆盖到 39.23 和界面打开检查。未以真实存档做有数据升级测试。
- [1.12.2 Forge 14.23.5.2860](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51975671801) 在 Android 37 x86_64 上安装、离线启动并读取运行日志，通过 L2。1280×582 下连续执行 12 次语言列表滑动，前 5 次均滚动，第 10 次回到顶部，余下两次停在顶部，未误切语言。未安装其他 Mod。

- [1.21.1 原版](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51975780383) 在 Android 37 x86_64 模拟器核实游戏文件、开启飞行模式、创建普通世界、保存退出，随后新进程重新进入同一世界并再次保存。两次日志的 level.dat 相同。此测试不属于 560 条加载器组合。游戏测试使用同一构建的 CI 测试签名，发布签名包另做覆盖安装检查。

### 仍待完成

- 560 项中 102 项已有上游记录但没有安装入口。Angelica、Cleanroom、NilLoader、Rift、Risugami ModLoader 和 ShadersMod 在本表中仍无可用入口。原版和光影包下载保持独立。不要把入口数作为兼容率。
- 未做 Android ARM64 手机上的完整 Microsoft 登录、游戏侧 TouchController、背包/多点触屏、后台恢复、光影渲染、全部 Mod 组合、30 分钟游戏与连续 10 次启动。联机和跨加载器方案待验证。没有 L3 或 L4 结论。
- 旧版更新源在不同地区的无 VPN 可用性未验证。本轮提供直接安装的测试包，未改应用更新清单。

### 复核

签名后的 APK 大小 350346618 字节，SHA-256 `ad276f236c503a9e04b2fb61fd3309db0074b90a945dc1fc2d642ec24e7e4277`。v2 和 v3 通过，签名证书 SHA-256 `ec5187d5ac13b70b96bcf6d9e0d25bbe07ef412179931681e3b442d78862d5ab`。工作簿中上游快照与实际内置依赖分列，法律文件以项目和随包原文为准。可在本报告对应的核查分支运行以下命令，导出时使用新文件名。

```sh
(cd audit/loader_matrix && python -B -m unittest test_evidence)
python audit/loader_matrix/review.py --inventory audit/loader_matrix/inventory-39.23.json --xlsx Cheems-39.23.xlsx
python host/verify-apk.py Cheems-Launcher-cheems.39.23.apk
python audit/integration/export_notices.py Cheems-Launcher-cheems.39.23.apk Notices-39.23.zip
```
