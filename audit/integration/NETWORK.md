# 08 · Making 接口核查

已核对 [Making](https://github.com/Cheems-gta/Making/tree/25d55fae5a3e577994386b16e23a7e7e06cae3fb) 的 Go 模块、native 目录和 Android 构建。当前 Launcher 的应用代码没有 Making 调用，不能把另一个项目的网络客户端记成启动器已有的房间功能。保留两边源码和数据，不发布任何连接配置。现阶段没有房间创建、发现、加入和状态同步通过验收的证据。

[Terracotta 的 Android 构建](https://github.com/burningtnt/Terracotta/blob/694980b02c9ef3c4511f830e6554e3f12b42aef1/Cargo.toml) 依赖其指定的 EasyTier 分支和 JNI，不能将通用 EasyTier 最新版本视为可直接替换项。[EasyTier 的 Android JNI](https://github.com/EasyTier/EasyTier/tree/f7186de73ef4fbd63f1c0b778fbd56919977058a/easytier-contrib/easytier-android-jni) 含 VpnService。暂不链接这两套网络组件，不申请新增权限。

集成前应先核实 Making 房间契约、授权、路由范围及生命周期。在单一网络服务下对照两台设备的加入、退出、切网、游戏进程异常结束和恢复。房间 UI 和状态由 Cheems 维护。回退仅停用新增适配层，不修改游戏实例、账户或系统网络配置。
