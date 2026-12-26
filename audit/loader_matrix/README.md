# 39.22 加载器核查记录

本批次基于用户工作簿的「加载器明细」和「数量统计」。工作簿 SHA-256 为 `82d062bc6c1b078ebed837571adb43a1d5b7cff1e41ba355968e11ad3fcfaa96`。基线提交 b208586，Mod 适配 3e2ed64，光影适配和发布构建 d37dddb。

## 统计口径

105 个版本与 17 种加载器共 560 个指定组合。其中 382 组有逐版本上游记录，178 组保持待调查。Mojang 正式版清单能匹配 104 个版本，未将 1.5 映射到其他版本。L1 表示有发行记录，不能据此判定可以下载、完整安装或正常进入世界。入口数包括本地文件导入。本轮 42 组新选项测试了默认加载器的依赖下载和断网复检，未提升到 L2。所有组合仍需分别验证 Android 实机运行和稳定性。

|类别|加载器|候选|上游记录|待查|现有入口|本轮依赖通过|范围与问题|
|---|---|---:|---:|---:|---:|---:|---|
|Mod|Cleanroom|1|1|0|0|0|只确认 1.12.2 发行。需独立适配 Java 25、安装器和原生库。|
|Mod|Fabric|50|50|0|50|0|复用 Knot。按游戏版核对映射，26 系列不附加旧映射。|
|Mod|Forge|104|75|29|23|0|旧版安装器、补丁流程和 Java 兼容性逐版待查。|
|Mod|Legacy Fabric|48|35|13|26|4|使用独立 intermediary 映射。更早的非 Main 启动入口待适配。|
|Mod|LiteLoader|38|16|22|11|0|官网安装器记录不保证旧下载地址仍然有效。|
|Mod|NeoForge|25|25|0|18|0|需匹配 NeoForm 目标、安装处理器和模块路径。|
|Mod|NilLoader|1|0|1|0|0|未确认逐游戏版本发行。Java Agent 不等于通用 Mod 加载器。|
|Mod|Ornithe|60|51|9|41|31|只使用精确匹配的 Gen 1 客户端映射，排除服务端配置。|
|Mod|Quilt|32|32|0|32|7|26 系列按具体配置核对。26.4 和 26.4.1 不列 0.30.2。|
|Mod|Rift|3|1|2|0|0|1.13 有上游发行记录，LaunchWrapper 适配待做。|
|Mod|Risugami ModLoader|20|0|20|0|0|未确认对应的可信历史发行文件、补丁方法和再分发权。|
|光影|Angelica|1|1|0|0|0|1.7.10 的依赖及渲染桥待核对，未加入自动安装。|
|光影|Iris|37|37|0|37|0|只自动提供通过平台和依赖检查的组合。暂停 1.17、1.18、1.18.1 Quilt 上的自动安装。|
|光影|NeOculus|12|1|11|0|0|1.21.1 需匹配 NeoForge 和 Embeddium，尚未接入引擎选择与配置。|
|光影|Oculus|9|8|1|5|0|已纠正 1.19 的 Rubidium 依赖。1.19.1 Forge 暂停自动安装。|
|光影|OptiFine|98|42|56|36|0|官方本地文件导入。须另查光影能力、Forge 混装和授权。|
|光影|ShadersMod|21|7|14|0|0|历史作者发布帖只能证明发行记录。旧链接和文件仍待验证。|

## 验证

- [构建与 Flutter 测试](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51901847276)
- [真实依赖下载和离线复检](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51933120907)使用 Cheems 的 prepareLoader。真实请求后禁止网络读取，确认本地缓存可以复用。inventory-39.22.json 保存本次结果，0 表示此轮没有做依赖实测。
- [签名和覆盖安装](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51932973035)
- [1.12.2 Forge 语言菜单滚动回归](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51901061070)使用 Android 37 模拟器，改动来自 8995de8。
- [首页更新和恢复联网后的手动检查](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51933451195)使用模拟器，手机所在网络的可达性仍待验证。

## 复核

在本目录使用 Python 3 和 openpyxl 运行以下命令。默认读取已存的证据，导出不访问网络。

```sh
python -B -m unittest discover
python -B review.py --inventory inventory-39.22.json --xlsx Cheems-39.22.xlsx
```

若要对比上游变化，在独立工作副本中执行 `python -B review.py --refresh` 后审阅 evidence.json 的差异。请求失败、缺失元数据和无法精确匹配均保留为待查。不要用变动后的记录倒推已发布 APK 的测试结果。重新导入工作簿执行 `python -B import_xlsx.py 文件路径`。
