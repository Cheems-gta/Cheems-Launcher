import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'browser_sign_in.dart';
import 'microsoft_auth.dart';

Future<OfflineGameProfile?> chooseOffline(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return null;
  final chosen = await showDialog<String>(
    context: context,
    builder: (_) => OfflinePicker(prefs: prefs),
  );
  if (chosen == null) return null;
  if (chosen.isEmpty) {
    if (BrowserSignIn.verifiedProfile(prefs) == null) {
      throw const AuthFailure('verified_profile_unavailable');
    }
    return BrowserSignIn.switchToOffline(prefs);
  }
  return BrowserSignIn.selectLocal(prefs, chosen);
}

class OfflinePicker extends StatefulWidget {
  const OfflinePicker({super.key, required this.prefs});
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
    } else if (BrowserSignIn.localNames(widget.prefs).any((n) => n.toLowerCase() == value.toLowerCase())) {
      setState(() => error = '已有同名档案，请直接选择');
    } else {
      Navigator.pop(context, value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final verified = BrowserSignIn.verifiedProfile(widget.prefs);
    final names = BrowserSignIn.localNames(widget.prefs);
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      title: const Text('离线登录'),
      content: SizedBox(width: 400, child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (verified != null) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.verified_outlined),
              title: Text(verified.playerName),
              subtitle: const Text('正版离线 · 完整单人游戏'),
              onTap: () => Navigator.pop(context, ''),
            ),
            const Divider(),
          ],
          Text('本地档案 · 官方试玩', style: Theme.of(context).textTheme.titleMedium),
          const Text('本地昵称没有游戏授权。使用已验证的正版档案可离线玩完整单人游戏。'),
          const SizedBox(height: 12),
          TextField(controller: name, textInputAction: TextInputAction.done,
            autocorrect: false, enableSuggestions: false, onSubmitted: (_) => create(),
            decoration: InputDecoration(labelText: '新玩家名称', hintText: '3–16 位字母、数字或下划线',
              border: const OutlineInputBorder(), errorText: error, errorMaxLines: 3)),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: create, icon: const Icon(Icons.person_add_alt_1),
            label: const Text('创建并选择试玩档案')),
          for (final n in names)
            ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.person_outline),
              title: Text(n), subtitle: const Text('官方试玩'),
              trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.pop(context, n)),
        ],
      )),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消'))],
    );
  }
}
