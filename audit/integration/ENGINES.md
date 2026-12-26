## 39.23 额外光影候选验证

1.21.1 NeoForge 的三个可选发行号 21.1.266、21.1.267 和 21.1.268 均满足此组合的两个最低要求。API 提供的 required 列表为空，不能省略 JAR 内声明的 Embeddium。

- [NeOculus 1.8.7](https://api.modrinth.com/v2/version/ZMibIRkN) 的 META-INF/neoforge.mods.toml 声明 oculus 和 iris 两个 ID，要求 Minecraft 1.21.1、NeoForge 21.1.0 以上、Embeddium 1.0.0 以上。配置名见 [Iris.java](https://github.com/Yuqi154/NeOculus/blob/442419165dc3a2e727892501b4f6e7cb08b5a0fa/src/main/java/net/irisshaders/iris/Iris.java#L754)，MODID 为 oculus。
- [Embeddium 1.0.15](https://api.modrinth.com/v2/version/J7b96IEd) 要求 NeoForge 21.1.15 以上，与 Sodium 冲突。该对文件不和 Iris + Sodium 叠加。
- 读取官方元数据、下载两个原件、核验 SHA-512 并在临时目录用正式 ModLibrary.import 导入，返回 2，ShaderPacks 识别 NeOculus。没有实机渲染证据。不开启安装时不会下载。撤回该提交不删除任何实例文件。
