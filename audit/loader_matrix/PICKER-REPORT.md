# Cheems Launcher 安装组件与旧版 Forge 回归

开发分支 `cheems-loaders-39-25`，上次交付 `671d416`，本批界面与运行代码 `51ef71a`。这是开发分支的分阶段验证，未发布更新。

## 交付和验收

- [完整差异表](picker-matrix.xlsx) 覆盖 105 个正式版本、17 种加载器、560 条候选，含原缺口 102 条和附件的 178 条光影候选。工作簿的 142 行发行证据用于对照，未直接作为安装数据。入口来自 Flutter 实际目录导出 [inventory-picker.json](inventory-picker.json)。
- 以游戏版本与加载器去重。有入口的组合从 39.25 稳定版的 280 条增至上次开发版的 287 条，再增至 303 条。原 102 个有发行证据的缺口已新增 23 个入口，剩余 79 个。另有 178 条缺少足够发行证据。这两个 178 的统计范围不同。
- L0 表示待查，L1 表示有上游发行依据，L2 要求本批应用内安装成功。每种组合的等级只反映已测构建。启动、退出、进入世界和保存分开记录。模拟器运行不计作 L3 或 L4。本批未做 Android 实体机、连续十次、30 分钟稳定性、真实光影包渲染及旧存档迁移测试。
- [分项运行记录](picker-checks.json) 列出 Android API 37 x86_64 模拟器各次测试所用提交、任务、证据压缩包和原始截图摘要。不同提交分开记录，记录以每个实例为准。同一组的其他实例失败会让整组变红，需结合各次子测试查看。GitHub 的截图工件会过期。

### 本批 Android 模拟器实测

15 个场景均在 Cheems 内完成安装、启动、退出并返回首页。12 个历史 Forge 版本按各修复节点验证，最后 3 个界面场景统一在 `51ef71a` 验证。它们没有全部在同一份 APK 上重跑。表中 L2 计数按加载器拆分，14 个 Forge 和 1 个 Oculus。原版单列，1.18.2 一次安装同时覆盖 Forge 和 Oculus。

| 游戏及选择 | 验证内容 | 任务 |
|---|---|---|
| 1.21.1 原版 | 进入普通单人世界，保存并核对 level.dat，随后退出 | [162085758331](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52400009434/job/162085758331) |
| 1.16.5 仅 Forge 36.2.42 | 未添加普通 Mod，运行日志确认 Forge 版本并进入主菜单 | [162085758189](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52400009434/job/162085758189) |
| 1.18.2 Forge 40.3.11 和 Oculus 1.6.4 | 自动安装 Rubidium 0.5.6，核对两个 JAR、运行日志和游戏内 Mod 列表 | [162085757737](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52400009434/job/162085757737) |
| 1.14.2–1.14.4、1.16.1–1.16.4、1.18、1.18.1 | 对应 9 个 Forge 构建进入主菜单，逐项构建号与任务见工作簿「模拟器测试」 | [各提交记录](picker-checks.json) |
| 1.15、1.15.1、1.15.2 | 访问器修复后重测通过，分别确认 Forge 29.0.4、30.0.51、31.2.62 | [162085109244](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52399814574/job/162085109244) |

## 修改与回退点

| 提交 | 范围和证据 |
|---|---|
| df2ece0、68d4c42、a9e99e5 | 优先接入 1.14.2–1.14.4、1.15–1.15.2、1.16.1–1.16.4、1.18、1.18.1 的 Forge，补齐 3 个 1.18 系列备选版本和历史光影。见 [19 个处理器结果](series-processors.json) 和 [首批回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52313782445)。首轮 2 个旧测试错误地限定了数量，已修正并[通过复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52315005475)。 |
| 2b53d64 | [移除前置 Mod 手选界面](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52315790727)。原资源下载页、必需依赖解析与冲突检查保留。67 份 Fabric 或 Quilt 光影配方核对了发行依赖、JAR 内的 fabric.mod.json 和嵌套组件。43 份不需要额外 Fabric API 的配方取消了该项。不删除用户的 JAR。 |
| c22ed09、fdca279、f883d5c | 为 1.19.2 至 1.21.11 之间的 8 个版本补入与 OptiFine 精确对应的 Forge 构建。分离两个分类，跨实例需确认。首次[三场景测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52316305325)的 1.16.5 构建下载依赖时遇到 HTTP 503，另有测试没有区分弹窗和背景中的相同文字，后续已分别复测。 |
| cdfe192、20883ab | 复用 1.16.5 所用的 Forge CoreMods 4.0.6 与 Nashorn 兼容组件，针对旧环境选用 Java 21 支持的脚本生成路径。7 个缺少旧版 Nashorn 的实例调整了库，8 个实例加入 JVM 参数。[补库回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52316943732)和[脚本回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52317290975)。1.18 初次安装后返回键未离开当前页，测试改点应用返回按钮。 |
| 09a5cb9 | 1.16.3 和 1.16.4 的 SecureJarHandler 访问失败。使用 Forge 1.16.5 对应的 ModLauncher 8.1.3 及必要模块参数，保留 JAR 校验。[两项模拟器回归均通过](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52319023576)。 |
| 80bb4ee | 1.15、1.15.1、1.15.2 的 ModLauncher 5 无法读取 Java 21 密封类元数据。在现有适配器中只调整指定摘要的访问器构造函数，拒绝未知输入，原 JAR 不变。[单独复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52399814574)。 |
| 51ef71a | [两分类排版及三场景回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52400009434)。分类单行显示，卡片顶部对齐。 |

各节点可按涉及模块单独回退，保留未受影响的提交。Forge 构建编号是安装清单、Java 分派和原生参数的共同索引，回退需同时核对三者，避免改变既有编号。没有修改更新、触控、账号或存档管理逻辑。

## 安装规则

1. 原版和只装加载器不会主动添加普通 Mod 或光影。现有资源下载页继续提供光影包。界面的「不添加光影」只取消本次选择，保留已安装文件。
2. 在光影页，已选平台按兼容配方过滤。从原版选择需要其他平台的引擎时，先选择具体平台和版本，再确认切换。取消确认或取消文件选择不会替换原选择。NeOculus 依赖 Embeddium，Oculus 根据发行配方带上 Rubidium 或 Embeddium。1.17 的 Iris 内嵌 Sodium，避免重复添加。
3. 附件 128 条原配方中，116 条可选，12 条未开放。包括 3 个 Quilt 与 1 个 Forge 的自动配方发行不匹配，以及 8 个本地 OptiFine 文件没有完全匹配的 Forge 版本。另补 7 条，合计 123 条可选配方。自动配方、独立导入与配套 Forge 导入分别为 83、25、15 条。普通光影包不作为引擎统计。
4. 本地 OptiFine 需用户自行提供官方 JAR。核对发布方的 [Forge 对照](https://optifine.net/downloads)、文件摘要和服务类后，用 Java 测试了 23 份文件的导入、识别和去重。只展示精确配套的构建。1.12.2 使用官网 G5 完成独立补丁测试，未把当前 Forge 2860 当成发布方列出的 2847。文件导入和补丁处理不代表已在 Android 渲染光影。
5. 1.17.1 的 37.1.1、37.1.0、37.0.127、37.0.103 均因处理器产物摘要不符未开放。Angelica、ShadersMod 等未核实的组合继续保留待查。未对所有候选承诺兼容。

## 可复核证据

- [最终界面自动检查日志摘录](picker-review.txt) 与 [GitHub 原任务](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52400009434/job/162085758205)。135 项 Flutter 测试、30 项兼容表测试、31 个 Forge 构建在线下载及断网缓存复用、8 项更新基线检查通过。检查了 185 个现代加载器配置、86 份原始光影配方，配方数含被运行时过滤的条目。没有向用户设备推送。
- 使用 `python audit/loader_matrix/report_picker.py 附件路径` 生成差异表。用 `python audit/loader_matrix/check_fabric_recipes.py 缓存目录` 复核已固定版本的 Fabric 依赖，缓存使用 Modrinth 版本 ID 命名的 JAR。两个脚本均不写入游戏实例。
