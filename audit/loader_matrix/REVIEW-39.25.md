# Cheems Launcher 加载器核查与验证

2026-12-28 · 稳定版 `966d328` · 运行代码 `69f7f72` · 分支 `cheems-loaders-39-25`

[下载完整差异表](compatibility-39.25.xlsx) · [模拟器记录](emulator-39.25.json) · [稳定版与开发版入口的校验值](route-proof-39.25.json)

## 范围

使用原工作簿 SHA-256 和 560 行逐项比对。稳定版使用 cc9b511 从未改动的 39.25 应用导出的实际入口。105 个游戏版本、210 条版本分类、17 种加载器，461 条目标和 99 条额外调查。运行时不读取工作簿。独立刷新上游，按游戏 ID 和加载器与 Flutter 导出的全部入口关联，复核相同应用版本下的选项变化。

| 按游戏版本和加载器去重 | 39.25 稳定版 | 开发分支 |
|---|---:|---:|
| 上游有发行证据 | 382 | 382 |
| 有入口，包括需要用户提供文件的导入项 | 280 | 287 |
| 有上游证据但缺少入口 | 102 | 95 |
| 没有足够的精确发行证据 | 178 | 178 |

本轮 178 条 L0、375 条 L1、7 条 L2。原 280 条入口及其可选版本不变。记录上游示例和应用实际版本时使用独立列。上游更新不直接推入下载列表。

| 游戏 | 新增 Forge 构建 | 每个构建下载的文件数 | 新增光影引擎 |
|---|---|---:|---|
| 1.7.10 | 10.13.4.1614-1.7.10 | 19 | — |
| 1.8.9 | 11.15.1.2318-1.8.9 | 20 | — |
| 1.13.2 | 25.0.223、25.0.222 | 46 | — |
| 1.16.5 | 36.2.42、36.2.41 | 64 | Oculus 1.4.8 与 Rubidium 0.2.13 |
| 1.18.2 | 40.3.12、40.3.11 | 65 | Oculus 1.6.4 与 Rubidium 0.5.6 |

## 验收口径

L0 保留调查候选，L1 有对应发行记录。入口、应用安装和启动分列。L2 需要应用内完成安装。安卓模拟器进主菜单另记，不升为 L3。L3 需要安卓实体机运行，L4 还需要稳定性测试。应用内安装测试使用干净的 Android 37 x86_64 模拟器，先预置已校验的原版文件，用 Cheems 界面选择并安装 Forge，然后断网，以本地档案启动。默认构建不额外加入第三方 Mod。备用构建另外测试，详见下表。旧版 39.23 的 [1.12.2 测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51975671801)只作历史对照。


### Android 模拟器分项记录

| Minecraft | Forge | 额外组件 | 应用安装 | 启动 | 等级 | 测试任务 |
|---|---|---|---|---|---|---|
| 1.7.10 | 10.13.4.1614-1.7.10 | 未添加 | 模拟器安装通过 | 断网进主菜单 | L2 | [b6c4990](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52114715542/job/161145545699) |
| 1.8.9 | 11.15.1.2318-1.8.9 | 未添加 | 模拟器安装通过 | 断网进主菜单 | L2 | [b6c4990](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52114715542/job/161145545699) |
| 1.13.2 | 25.0.223 | 未添加 | 模拟器安装通过 | 断网进主菜单 | L2 | [69f7f72](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52305082160/job/161761305105) |
| 1.13.2 | 25.0.222 | 未添加 | 模拟器安装通过 | 断网进主菜单 | L2 | [843225c](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52305323568/job/161762109228) |
| 1.16.5 | 36.2.42 | 未添加 | 模拟器安装通过 | 断网进主菜单 | L2 | [d572a16](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52301755128/job/161750114645) |
| 1.16.5 | 36.2.41 | Oculus 1.4.8 + Rubidium 0.2.13 | 模拟器安装通过 | 断网进主菜单 | L2 | [e03b5ca](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52307879102/job/161770736202) |
| 1.18.2 | 40.3.12 | 未添加 | 模拟器安装通过 | 断网进主菜单 | L2 | [d572a16](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52301755128/job/161750114504) |
| 1.18.2 | 40.3.11 | Oculus 1.6.4 + Rubidium 0.5.6 | 模拟器安装通过 | 断网进主菜单 | L2 | [e03b5ca](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52307879102/job/161770736586) |

以应用内安装、游戏日志、原始截图、退出检查交叉核对。兼容性表中每个组合只计一次，Forge 总表采用默认构建。备用构建的测试环境和结果单列。

### 实际复现与修复

- [首次测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52111205765)在 1.8.9 初始化 FMLNetworkHandler 时缺少 Log4j 旧接口 Integers.parseInt。补足所需签名，保留现用日志库。
- [第二轮](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52112743750)定位到 1.7.10 和 1.8.9 注册物品时都调用了 Java 21 已移除的 ReflectionFactory.newFieldAccessor。以官方类在本地重现。两版单独接入注册适配器，保留原有查询、类型检查、错误处理以及 1.12.2 原路径。
- [最终旧版复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52114715542)两台模拟器均成功安装、断网启动、显示 Forge 主菜单并通过退出检查。已人工核对两张原始截图左下方的游戏和 Forge 版本，与启动日志一致。保留 L2。记录见 emulator-39.25.json。
- 1.13.2 和 1.16.5 从安装器按摘要提取配套文件。1.13.2 的 Java 21 访问器适配只针对特定 ModLauncher 类的已知 SHA-256，保留原文件。1.18.2 的启动模块导出只作用于该版本 Forge。
- [三个 ModLauncher 默认构建的模拟器检查](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52301755128)1.16.5、1.18.2 通过。1.13.2 首轮进入 Forge 错误界面，已看到游戏图形输出及 Forge 日志，但 TypeResolver 返回 Unknown，未进主菜单。
- [1.13.2 修复后复测](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52305082160)只更换两个 1.13.2 构建的运行时 TypeTools，保留安装器和安装处理器。Java 21 下，用相同监听器字节码测试，0.6.0 和 0.6.1 返回 Unknown，0.8.1 和 0.8.3 成功识别事件类型。复用现有 0.8.3。
- [备用版本及 Oculus](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52305323568)1.13.2 的备用构建通过。1.18.2 的 Oculus 组合通过。1.16.5 画面已进主菜单，但日志缺少 Oculus 字样，首轮断言失败，未执行退出步骤。
- [打开游戏内 Mods 列表复核](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52307879102)时，1.16.5 和 1.18.2 的实际文件、进程打开的两个 JAR、列表里的组件名称和版本均匹配。均正常退出。[1.16.5 第二台模拟器复核](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52309236915)同样通过。只测试了这两组具体的 Forge 和 Oculus 构建，不外推到其他组合。未安装光影包。
- 未验证安卓实体机、真实第三方 Mod 存档、光影渲染、30 分钟游玩、保存重进或 10 次连续启动。未发布 APK，未部署更新服务。下次发布验证事项见 [更新冻结基线](BASELINE-39.25.md)。

## 回归证据

- [应用构建与下载回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52114715542)通过了 560 项目录对比、8 组实际 Flutter 下载与禁止联网后的缓存复检、133 项 Flutter 回归、15 组 Java 运行检查、24 项 Python 测试、原生编译、APK 签名有效性和内容检查。构建覆盖 arm64-v8a 和 x86_64。未进行正式更新签名比对或覆盖安装。
- 8 组均使用 prepareLoader 从空目录下载。再用拒绝任何网络请求的客户端重试，返回类路径相同。旧版两份 universal 文件与官方安装器内文件字节一致。实际入口的 GitHub 证据包经 SHA-256 复核并逐字节比对 inventory-39.25.json。
- Linux x86_64、OpenJDK 21.0.13 下，6 个使用处理器的构建通过 ForgeInstallProbe 调用生产流程，产物 SHA-1 与官方安装清单一致，二次调用命中缓存。独立临时目录内写入截断文件和与之匹配的旧缓存标记，6 组均恢复后复用。最初的无图形探针均止于缺少 liblwjgl.so，该环境没有 Android 图形库。桌面探针和安卓结果独立记录。
- 162 份现代加载器配置共 1411 条唯一下载路径，86 份光影配置共 118 个唯一 Modrinth 文件经元数据校验。两组新增光影下载 4 份真实 JAR，核对 SHA-512、ZIP、模组 ID 和 FML 版本。桌面 JVM 调用生产 ModLibrary 导入成功，重复导入为 0，临时 Embeddium 冲突回滚后原文件一致。
- 原始截图 ZIP 与其中截图分别保留 SHA-256，运行链接、日志摘录和已知失败原因见模拟器记录。任何截图或日志证据只用于对应的构建和测试环境。
- 1.16.5 首轮断网运行的日志还出现了无法联系认证服务及 LWJGL Java 和原生库版本不一致的提示。该次到达主菜单，尚不能排除后续渲染风险，本轮未改变认证或图形后端。

## 原 102 条缺口的复核结论

1. Forge 52 条。官方游戏分组和 Maven 坐标交叉核对。40 份安装器通过摘要和入口类核对，其中新增 5 条。另 [35 份](forge-pending-39.25.json) 已读取运行库、启动目标和客户端安装步骤。15 份内置 JAR 已复核摘要及 Tweaker，20 份提取处理器顺序和客户端预期摘要，未实际运行。1.14.2、1.14.3、1.15、1.15.1 声明的 TypeTools 在最小探针中失败。不能据此推断完整游戏一定失败。12 个早期版本的标准安装器摘要返回 HTTP 404。按官方历史页找到 4 个 client.zip 和 8 个 universal.zip，均核验摘要及 ZIP 完整性，均不含 install_profile.json，待适配早期安装方式。
2. Legacy Fabric 9 条和 Ornithe 10 条。19 份实际映射包的摘要和命名空间已核对。仍需处理历史入口和 Ornithe 原版配置。Mojang 清单匹配 104 个正式游戏 ID，未将 1.5 映射至其他版本。1.6.1、1.6.2、1.6.4 的原版元数据未声明 Java 版本。
3. NeoForge 7 条。26 系列的 NeoForm 目标与官方安装器已核对。原版要求 Java 25，处理器、模块路径和启动待验证。1.21.1 与 26.4.1 的上游发行示例发生变化，没有自动替换应用配置。
4. LiteLoader 5 条。按 [HMCL 固定清单](https://github.com/HMCL-dev/HMCL/blob/fddc1324c4f91e07fa9237719866c0416a9f33d9/HMCLCore/src/main/resources/assets/liteloader/versions.json) 核对启动类与依赖，对应官方 HTTPS 文件在本轮均返回 HTTP 500。Cleanroom 1 条，安装器明确要求 Java 25 与 Foundation。Rift 1 条，内置配置指定 LaunchWrapper 1.12 和 Mixin 0.7.11-SNAPSHOT，含 HTTP 依赖源，缺少官方文件摘要。
5. Oculus 3 条，新增 2 条。1.19.1 的 [Oculus](https://api.modrinth.com/v2/version/rR8ZrdCw) 精确要求 [Rubidium 0.6.2b](https://api.modrinth.com/v2/version/6YKudvQ5)，后者仅标注 1.19.2。0.6.1 虽列出 1.19.1，但不符合指定依赖，暂停自动安装。ShadersMod 7 条只有历史发布证据。OptiFine 6 条待核对本地导入和渲染。Angelica 1 条已核对 FML 插件与 MixinTweaker，仍需实测 GTNH Lib、UniMixins 与渲染桥。

## 阶段和回退

| 节点 | 范围 | 结果 |
|---|---|---|
| 966d328、cc9b511 | 稳定参照和更新指纹 | [原入口检查](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52088690953)通过 |
| f31ffba、07224b6 | 1.18.2 Forge | [首次计数断言失败](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52088920567)，补验第二构建 |
| 773ce51、696a557 | 1.18.2 Oculus，旧 Forge | [旧配置计数失败](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52089284072)，修订后[通过构建](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52089624131) |
| 34e54fc、a5d02b0 | 三个 ModLauncher 版本和 1.16.5 Oculus | [下载、编译通过](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/52110631627) |
| 977f5b4、275889d、b6c4990 | 旧版启动两次故障及修复 | 1.8.9、1.7.10 经模拟器复验 |
| 29f2275、a7bc850、96c5291 | 差异证据、导入回滚、中断恢复 | 2 组光影导入、6 组恢复通过 |
| fd4b51b、8439c5a | 早期分发核对、HMCL 交叉检查 | 24 项 Python 回归通过 |
| d572a16、defeb97 | 三个现代版本的独立设备流程、差异导出 | 仅涉及测试和审计 |
| 69f7f72 | 1.13.2 事件解析适配 | 两份配置重建，8 组下载与缓存、133 项 Flutter 测试通过 |
| 843225c、b5ee196、c2e3f57 | 备用构建测试和 39.25 基线复核 | 560 条入口逐项对比，保留首次错误记录 |
| 0c7e5a2 | 35 份安装器和四种 TypeTools 对照 | 29 项 Python 测试通过，未开启额外安装入口 |

e03b5ca、61f24c7 分别增加游戏内列表复核和独立复测。4c110f9 记录截图校验。最终离线回归通过 30 项 Python 测试。

每个节点可查独立差异。撤回某个 Forge 配置时先撤依赖它的新增光影配方，再撤对应游戏版本的入口和配置，保留其他版本和运行编号。每次变动后重跑目录差异、实际下载、构建和对应设备检查。不修改实例，不部署更新服务。

## 如何复核

在仓库根目录执行。生成工作簿需要 openpyxl，读取已提交的证据，不需要联网。

```sh
python3 -B audit/loader_matrix/check_update.py
python3 -B -m unittest discover -s audit/loader_matrix
python3 -B host/test/loader_profiles.py
python3 -B audit/loader_matrix/report_3925.py compatibility.xlsx
# 下载配套证据包后，在本地对照截图
python3 -B audit/loader_matrix/check_screenshots.py verification.zip
```

refresh-39.25.json 只存相对历史记录的变化。在线复查时用 review.collect() 写到临时 JSON 再传给 forge_inspect.py。mojang_java.py、forge_archives.py、other_inspect.py、inspect_historical.py、inspect_lite.py、verify_oculus.py 独立输出元数据。

inspect_remaining_forge.py 可传入包含 35 个原始安装器的缓存目录（按游戏版本命名 JAR）。probe_listener.py 用 JDK 21 检查四个固定摘要的 TypeTools。两者不传目录时从 Forge Maven 读取，均只输出 JSON。

probe_oculus_import.py 接受工作流固定摘要的 android-json.jar。重跑中断恢复检查需编译 cheems-bootstrap.jar 与 audit/ForgeInstallProbe.java，并准备已校验的 libraries 和 versions 目录。把共同父目录作为 probe_forge_cache.py 的参数。每个配置在新建的临时目录测试。
