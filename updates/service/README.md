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
