# Cheems Android 更新签名

固定包名为 `win.cheems.launcher.autonomous.stable`。发布证书 SHA-256 为 `ec5187d5ac13b70b96bcf6d9e0d25bbe07ef412179931681e3b442d78862d5ab`。后续版本必须沿用同一把私钥，并提高 Android versionCode。不得将私钥、口令或签名目录打包、提交或上传为构建产物。维护者需在安全的持久位置保管备份。切勿直接发布由临时调试证书签发的 CI 安装包。

1. 核对工作流提交、产物摘要、源码包提交、应用清单和测试结果。在私有环境用 Android Build Tools 35 或更高的 apksigner 签发 APK。保留原对齐方式，使用 v2 和 v3 签名。用 `apksigner verify --verbose --print-certs` 核对签名。
2. 运行 `python3 audit/signing/prepare.py prepare ci.apk signed.apk signature.json`。脚本核对两份 APK 的实际应用文件一致，导出公开的 Android 签名块及摘要。需要 Python 3.11 或更高版本。不要关闭 Python 断言。
3. 运行 `python3 audit/signing/prepare.py apply ci.apk reconstructed.apk signature.json` 并比对签名文件。发布工作流复核构建来源、证书、包名、版本号和整包 SHA-256。
4. 在 GitHub 发布相应版本、APK 和源码。先匿名下载确认字节数和 SHA-256，再提交 `updates/android.json`。更新清单只含 version、code、size、sha256，应用仅从本仓库对应的 Release 获取 APK。

应用只在用户点「检查更新」时访问更新清单。下载通过 HTTPS，拿到完整文件后验证长度和 SHA-256。Android 桥接层再次校验摘要、包名、签名与更高的版本号，最后由系统安装器提示用户确认。用户无需卸载旧应用。旧包名的预览版不适用这一机制。
