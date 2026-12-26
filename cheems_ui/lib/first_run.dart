import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'launcher_scenery.dart';

const agreementKey = 'cheems_agreement_v2';

const terms = '''Cheems Launcher 是非官方的 Minecraft Java 版启动器，与 Mojang 或微软没有隶属关系。请遵守 Minecraft 最终用户许可协议及所用服务的条款。

使用本地档案、下载版本和管理 Mod 无需登录微软。已获得 Java 版使用许可的玩家可直接使用本地档案离线玩单人和已安装的 Mod。离线档案不授予游戏所有权。官方试玩有时间限制，需单独选择。局域网与多人入口由游戏管理。正版服务器和 Realms 需要有效的微软在线会话及相应权限。

Mod 可以在游戏进程中运行代码。请只使用可信来源的文件，并在更换版本、卸载应用或调整模组前备份存档。''';

const privacy = '''同意后，启动器会向 Mojang 获取版本列表，并通过 Cheems 更新服务及已配置的 Gitee 仓库检查版本。仅在你确认后下载更新，可能由 Cloudflare 或 Gitee 分发。下载游戏和搜索模组时会向相应的文件服务、Modrinth 等发送版本、搜索词和必要的网络请求。第三方服务可获知请求来源的 IP 地址。

选择微软登录时，通过微软网页完成设备授权，向微软、Xbox 和 Minecraft 服务验证账号与所有权。启动器不收集微软密码。访问令牌用于当前会话，不写入本地档案。

昵称、已验证的玩家名称和标识、游戏文件、控制设置及诊断记录保存在本机。报错记录只保留最近 20 条游戏错误摘要，可在设置中复制或清空，不自动上传。退出账号会移除缓存授权。清除应用数据会同时删除本机档案和私有存档。分享诊断信息前请自行检查内容。''';

void showPolicy(BuildContext context, bool isPrivacy) {
  showDialog<void>(context: context, builder: (dialog) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
    scrollable: true,
    title: Text(isPrivacy ? '隐私政策' : '用户协议'),
    content: SizedBox(width: 540, child: Text(isPrivacy ? privacy : terms,
      style: const TextStyle(height: 1.55))),
    actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('返回'))],
  ));
}

class FirstRun extends StatefulWidget {
  final Widget child;
  final LauncherAppearance appearance;
  const FirstRun({super.key, required this.child, this.appearance = const LauncherAppearance('meadow')});
  @override
  State<FirstRun> createState() => _FirstRunState();
}

class _FirstRunState extends State<FirstRun> {
  bool? accepted;
  bool saving = false, failed = false;
  @override
  void initState() { super.initState(); read(); }

  Future<void> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) setState(() => accepted = prefs.getBool(agreementKey) ?? false);
    } catch (_) {
      if (mounted) setState(() { accepted = false; failed = true; });
    }
  }

  Future<void> accept() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final ok = await (await SharedPreferences.getInstance()).setBool(agreementKey, true);
      if (!ok) throw StateError('save failed');
      if (mounted) setState(() => accepted = true);
    } catch (_) {
      if (mounted) setState(() { saving = false; failed = true; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (accepted == true) return widget.child;
    return Scaffold(body: Stack(fit: StackFit.expand, children: [
      LauncherScenery(scenery: widget.appearance.scenery, wallpaperPath: widget.appearance.wallpaperPath),
      SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(14),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 610),
          child: GlassPanel(opacity: .91, radius: 22, child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
            child: accepted == null ? const LinearProgressIndicator() : Column(
              mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.terrain_rounded, color: Color(0xff397b60), size: 34),
                  const SizedBox(width: 10),
                  Expanded(child: Text('Cheems Launcher', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold))),
                ]),
                const SizedBox(height: 12),
                const Text('欢迎使用 Cheems。请先阅读用户协议和隐私政策。本地单人和装卸 Mod 无需微软登录。请仅使用已获授权的游戏。', style: TextStyle(height: 1.5)),
                Wrap(spacing: 12, children: [
                  TextButton(onPressed: () => showPolicy(context, false), child: const Text('用户协议')),
                  TextButton(onPressed: () => showPolicy(context, true), child: const Text('隐私政策')),
                ]),
                if (failed) const Text('无法保存设置，请检查本机存储空间后重试。'),
                const Divider(),
                Align(alignment: Alignment.centerRight, child: Wrap(spacing: 12, children: [
                  TextButton(onPressed: saving ? null : () => SystemNavigator.pop(), child: const Text('不同意并退出')),
                  FilledButton(onPressed: saving ? null : accept, child: const Text('同意并继续')),
                ])),
              ],
            ),
          )),
        ),
      ))),
    ]));
  }
}
