# Cheems 安卓直连更新

39.6 起，客户端只从 `https://updates.cheems.win/android.json` 读取清单，按版本号生成同域 APK 地址，拒绝重定向。正式 Worker 没有外部下载逻辑。GitHub 保存源码、公开发行副本和兼容旧客户端的清单。

## 发布

1. 按[签名流程](../../audit/signing/README.md)核对签名和公开发行文件。检查 Workers 和 KV 免费额度，预留新 APK 空间。旧版保留到覆盖升级和回滚验证完成。每份约 300 MiB，不要无限累积。
2. 在仓库根目录运行以下命令。示例中 old.json 和 new.json 是已核实的清单，old.apk 和 new.apk 是相应公开签名包。临时文件放在仓库外。

```sh
python3 updates/service/blocks.py old.json old.apk > old.blocks
python3 updates/service/blocks.py new.json new.apk > new.blocks
python3 updates/service/render.py --current cheems.39.5 --stage cheems.39.6 old.blocks new.blocks > import.mjs
```

3. 仅更新绑定到 updates.cheems.win 的模块型 Worker `cheems-android-updates`，保留同名 KV 命名空间的 `APK` 绑定。临时部署 import.mjs，旧版仍为当前版本。运行 `python3 updates/service/verify.py new.blocks`，触发服务端读取固定发行文件并按 SHA-256 校验每段。确认所有 KV 键已写入。失败时保持旧版清单，移除临时导入代码。
4. 先用 `python3 updates/service/render.py --current cheems.39.5 old.blocks new.blocks > serve.mjs` 生成纯 KV 版本并部署。再次读取新包，逐字节比对签名包，检查 HTTP 200、206、416 和无跳转。再将 --current 切到 cheems.39.6 并部署，检查正式清单和客户端续传。若有问题，将 --current 切回已验证旧版。不得让客户端回退到其他域名或降低安装签名要求。
5. 最后更新仓库里的旧版清单并记录测试结果。Android 安装确认由系统处理。手机侧无法通过修改清单改变 39.5 及以前版本写死的请求域名。

## 39.8 的 Gitee 更新线路

39.8 同时请求 Cheems 和 Gitee 的 android.json，使用两者中版本号较高的有效结果。两份清单版本号相同但摘要或大小不一致时停止更新。仅从 Gitee 仓库自己的清单启用分卷。客户端只接受固定仓库及指定 HTTPS 文件域名，并校验范围、整包摘要、包名、版本号和签名证书。手机不保存任何 Gitee 令牌。39.6 本身只能从原域名获取更新。

公开仓库为 `Cheemsvery/cheems-updates`，默认读取 master，失败时尝试 main。根据 [Gitee 发行版文档](https://help.gitee.com/repository/release/create)，普通仓库每个附件上限 100 MB，总计 1 GB。每份约 294 MiB 的 APK 按 80 MiB 分卷，三版后要核对余量。同步过程不会删除任何旧发行版。

发布者用已受保护的仓库 Actions 密钥 `CHEEMS_GITEE_TOKEN` 授权写入。只有受信任的维护人员能修改发布分支及工作流时才应启用此密钥。不得把令牌放在源码、聊天或客户端中。没有密钥时只运行测试并记录警告。工作流成功不等于镜像发布成功，需要核对匿名回读结果。

- 工作流读取已发布的 APK，用对应版本的签名记录和清单核对整包。确认目标仓库可匿名访问，按同名标签发布附件。首次初始化时先放置未启用分卷的清单。四个分卷全部匿名回读一致后才写入 `giteePartSize`。失败可重跑，不会覆盖同名附件。
- 配好密钥后，可在 Actions 重新运行最近一次 `Cheems Gitee update mirror` 工作流。若当前默认分支没有列出此工作流，在 runtime-autonomy 的对应提交打开运行记录。确认输出含 `Gitee feed and all volumes available`，再测试关闭原线路的手机实际下载。
- 本地验证命令为 `python3 -B updates/service/test_gitee.py`。分卷准备命令为 `python3 updates/service/gitee_release.py updates/android.json signed.apk 新目录`。
