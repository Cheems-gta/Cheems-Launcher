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

## 39.19 起的分块静态文件

39.19 保留旧包的 KV 读取路径，新增静态资源绑定 BIN。使用 39.19-catalogue.json 中的版本、字节数及完整摘要。带 assets 的版本从 Workers Static Assets 读取。每次部署都要提交仍在使用的静态文件清单。旧的纯 KV 部署脚本不适用于含静态文件的版本。

1. 核对签名和源码。将每个静态版本的 APK 放在同一目录，用 static-release.py 传入目录清单文件、APK 目录、输出目录以及 --current 旧版本。生成的 assets.json 使用按 SHA-256 命名的 16 MiB 分块，文件标识为每块 SHA-256 的前 32 个十六进制字符。
2. 按 [Cloudflare 静态资源直传流程](https://developers.cloudflare.com/workers/static-assets/direct-upload/) 注册清单并上传要求的块。保留 APK 的 KV 绑定及原有设置，增加 BIN 静态资源绑定，开启 run_worker_first。完成验证前保持旧的 --current，新旧 APK 地址都必须可读。临时上传凭据不得写入仓库。
3. 按 verify.py 核对每一块，再核对整包、跨块续传、416、旧包及无重定向。最后仅修改 current，保留已上传资源。核对线上清单后同步 updates/android.json。回滚时保持旧包可用。
4. 运行 node --test updates/service/*.test.mjs 和 python3 -B updates/service/test_gitee.py。Gitee 需要独立的仓库写入权限，直连上线不代表镜像生效。

### 大文件复检与定时任务 CPU 上限

Gitee 下载可从 releases/download 跳到同一仓库的 attach_files 数字编号，再跳到 foruda。仅接受对应分卷名，所有公开读取不带令牌。已发布 39.23 不认识第一跳，仍可能回退直连。上传改为原生流传输，任务重试时先复用已有文件。默认在 Worker 中逐卷匿名回读并校验整包。

若定时任务在完整回读时反复超出 CPU 上限，发行维护者可以在受信任的发布机完成同一项检查。先核对发布签名与当前生产清单。运行以下命令，输出到仓库之外的新文件。

```sh
python3 -B updates/service/gitee_receipt.py updates/android.json "$SIGNED_APK" "$RECEIPT"
```

该工具校验源 APK 大小与 SHA-256，无凭据下载每个公开分卷并逐字节比对，检查下载前后的发行附件列表。只有全部通过才输出复检记录。用有写入权限的维护账号在 Worker 的私有 STATE 命名空间中写入这份 JSON，键为 sync/readback/ 加完整 APK SHA-256，设置短期有效期。不可接收其他人提供的复检记录。同步时再次匹配版本、完整摘要、仓库、发行编号、分卷名、大小及附件编号。任一变化拒绝发布。缺少记录时仍走完整回读。手机端仍校验整包、包名、版本号及签名。

### 39.23 更新至 39.24 的兼容处理

39.23 的更新器先拒绝 Gitee 的附件编号地址。当直连分块中断，续传再切回 Gitee 时会把跳转错误显示给用户。仅对已签名的 cheems.39.24（1428），Gitee 保留公开清单，省略 giteePartSize。旧版重新检查后按 16 MiB 从 updates.cheems.win 下载，连接中断时续传仍走直连。已发布的 5 个分卷不删除。39.24 以后的目标包继续启用完整校验后的分卷。设备必须能连接直连域名，无法连接时需用其他渠道取得相同签名的完整 APK 覆盖安装。

回退此策略时恢复目标版本的分卷发布逻辑，并清除对应的同步成功缓存或让新版同步器识别 directOnly 状态变化。重新校验公开分卷后才恢复标识。不要修改版本号、摘要或签名。
