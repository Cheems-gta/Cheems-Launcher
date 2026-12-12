import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'browser_sign_in.dart';
import 'microsoft_auth.dart';

Future<OfflineGameProfile?> chooseOffline(BuildContext context, {bool trial = false}) async {
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return null;
  final chosen = await showDialog<String>(
    context: context,
    builder: (_) => OfflinePicker(prefs: prefs, trial: trial),
  );
  if (chosen == null) return null;
  if (trial) return BrowserSignIn.selectTrial(prefs, chosen);
  if (BrowserSignIn.verifiedProfile(prefs) == null) {
    await BrowserSignIn.saveName(prefs, chosen);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('档案已保存。首次完整游玩需在本应用用微软账号验证 Java 版所有权。')));
    }
    return null;
  }
  return BrowserSignIn.switchToOffline(prefs, nickname: chosen.isEmpty ? null : chosen);
}

class OfflinePicker extends StatefulWidget {
  const OfflinePicker({super.key, required this.prefs, this.trial = false});
  final bool trial;
  final SharedPreferences prefs;
  @override
  State<OfflinePicker> createState() => _OfflinePickerState();
}

class _OfflinePickerState extends State<OfflinePicker> {
  final name = TextEditingController();
  String? error;

  @override
  void dispose() { name.dispose(); super.dispose(); }

  void create() {
    final value = name.text.trim();
    if (!BrowserSignIn.validName.hasMatch(value)) {
      setState(() => error = '请输入 3 至 16 位英文字母、数字或下划线');
    } else if (BrowserSignIn.localNames(widget.prefs, trial:widget.trial).any((n) => n.toLowerCase() == value.toLowerCase())) {
      setState(() => error = '已有同名档案，请直接选择');
    } else {
      Navigator.pop(context, value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final verified = BrowserSignIn.verifiedProfile(widget.prefs);
    final names = BrowserSignIn.localNames(widget.prefs, trial:widget.trial);
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      title: Text(widget.trial ? '官方试玩' : '离线登录 · 完整单人'),
      content: SizedBox(width: 400, child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.trial && verified != null) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.verified_outlined),
              title: Text(verified.playerName),
              subtitle: const Text('正版离线 · 完整单人游戏'),
              onTap: () => Navigator.pop(context, ''),
            ),
            const Divider(),
          ],
          Text(widget.trial ? '试玩档案' : '本地玩家档案', style: Theme.of(context).textTheme.titleMedium),
          Text(widget.trial ? '仅进入官方限时试玩。'
              : verified == null ? '可先保存昵称。首次完整游玩需在本应用验证一次 Java 版所有权，以后可离线进入单人世界并使用已安装的 Mod。'
              : '本地昵称沿用此账号的玩家 ID 和存档。可断网游玩，支持已安装的 Fabric Mod。'),
          const SizedBox(height: 12),
          TextField(controller: name, textInputAction: TextInputAction.done,
            autocorrect: false, enableSuggestions: false, onSubmitted: (_) => create(),
            decoration: InputDecoration(labelText: '新玩家名称', hintText: '3–16 位字母、数字或下划线',
              border: const OutlineInputBorder(), errorText: error, errorMaxLines: 3)),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: create, icon: const Icon(Icons.person_add_alt_1),
            label: Text(widget.trial ? '创建并选择试玩档案' : verified == null ? '保存本地档案' : '创建并离线登录')),
          for (final n in names)
            ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.person_outline),
              title: Text(n), subtitle: Text(widget.trial ? '官方试玩' : verified == null ? '待首次验证' : '完整单人'),
              trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.pop(context, n)),
        ],
      )),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消'))],
    );
  }
}
