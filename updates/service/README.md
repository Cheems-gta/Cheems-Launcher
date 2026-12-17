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

### 自动发布

独立的 Cloudflare Worker `cheems-gitee-sync` 每五分钟执行一次，仅提供 scheduled 入口，关闭 workers.dev、预览及所有公开路由。绑定 `UPDATES` 指向 `cheems-android-updates` 服务，`STATE` 为同一个 KV 命名空间。源文件为 `gitee-cron.mjs`，部署时按模块加载。密钥只通过后台的 Secret 类型设置 `CHEEMS_GITEE_TOKEN`。密钥只发往固定仓库的 Gitee 写入接口，写入请求禁止自动跳转。不要在公开 Worker、源码、脚本或日志里设置令牌。更新代码时保留 Secret 绑定。

- 检查原服务当前清单，只同步版本号 1412 起的正式签名包。未授权时不访问 Gitee。目标仓库必须公开。遇到已有清单，拒绝降级及相同版本号替换。首次初始化先放置未声明分卷的清单。然后创建发行版，按固定文件名流式上传各卷。
- 在无凭据状态下回读各卷，按顺序计算整包 SHA-256 并与原清单比对。全部通过后才设置 `giteePartSize`，再次读取公开清单。网络失败或附件不一致时按退避间隔重试，最多六小时。同一文件跳过重复上传，任何损坏附件都需要维护者人工核实，不自动删除。
- 在 KV 的 `sync/gitee-v1` 检查版本、状态和重试时间，状态为 verified 表示对应版本已完成自动发布检查。仍需在实际网络和手机上验证连通性。重新发布前要核对剩余额度和旧版保留情况。
- GitHub 上的 `Cheems Gitee update mirror` 只作手动备份。不要让两个发布器同时写入同一仓库。若确需手动切换，先停用定时任务，再配置受保护的 Actions 密钥。建议只保留一个活动令牌。
- 本地模拟测试使用 `node --test updates/service/gitee-cron.test.mjs` 和 `python3 -B updates/service/test_gitee.py`。准备分卷使用 `python3 updates/service/gitee_release.py updates/android.json signed.apk 新目录`。
