# Cheems 39.20 · 三种背景的实际效果

在「设置 → 外观与背景」选中一张背景。返回主页，强制关闭并重新打开 Cheems，然后启动 1.12.2 Forge。点图可查看原始截图。

| 预设 | 重开后的首页 | 游戏加载页 |
| --- | --- | --- |
| [开阔草原](meadow-theme-selected.png) | ![草原首页](meadow-theme-restart.png) | ![草原加载](meadow-launch-3.png) |
| [蔚蓝海岸](coast-theme-selected.png) | ![海岸首页](coast-theme-restart.png) | ![海岸加载](coast-launch-3.png) |
| [暖阳山谷](sunrise-theme-selected.png) | ![山谷首页](sunrise-theme-restart.png) | ![山谷加载](sunrise-launch-3.png) |

## 验证范围

- [应用源码 2a71e02](https://github.com/Cheems-gta/Cheems-Launcher/commit/2a71e02cc8cd1ef57b371b58b562dfc1b3117edd) 通过 [119 项 Flutter 测试和 APK 构建检查](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51868128393)。
- [背景回归测试 b7ee9b6](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51868592066) 在三个全新 Android 37 x86_64 模拟器中分别运行。首页分辨率为 1280 × 720，游戏为 1280 × 582。草原组先选海岸再选回草原。三个空 Mods 文件夹的 1.12.2 Forge 实例均到达主菜单并正常退出。
- 在安装 Pillow 后运行 `python3 audit/scenery-39-20/compare.py`。脚本读取本目录截图，对比首页中央和加载页两侧的原图取样。每次取样必须与所选 WebP 最接近，并满足误差上限。查看 [12 次取样结果](checks.txt)。
- [签名安装验证 89b841a](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51869395002) 通过全新安装和从 39.19 覆盖安装。版本号为 1424。[安装包及对应源码](https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-39.20)
- [更新清单 bd83bd5](https://github.com/Cheems-gta/Cheems-Launcher/commit/bd83bd5) 已生效。直连下载和 GitHub 下载均与签名包的 SHA-256 一致，直连的 21 段续传校验通过。

本次没有在实体手机上测试。相册自选图片、其他版本或加载器、第三方 Mod、长时间游玩和重复启动稳定性还需另外验证。

## 从 39.14 更新

[应用内更新测试 f2c7f64](https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51870069745) 同时覆盖首页自动提示、断网后重新联网并手动检查。两个 Android 37 模拟器都从已发布的 39.14 下载 39.20，完成系统安装并再次打开首页。安装后的版本号为 1424。

Gitee 的更新清单仍返回 404。GitHub 测试机用命令行单独请求直连清单时收到 Cloudflare 的 403 验证页，模拟器内两次应用请求都通过了。尚未验证用户手机所在网络。
