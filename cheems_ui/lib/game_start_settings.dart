import 'package:flutter/material.dart';
import 'fcl_backend.dart';
import 'package:shared_preferences/shared_preferences.dart';

String graphicsKey(String version) => 'game_compatibility_graphics.$version';

class GameStartSettings extends StatefulWidget {
  final String version;
  const GameStartSettings({super.key, required this.version});

  @override
  State<GameStartSettings> createState() => _GameStartSettingsState();
}

class _GameStartSettingsState extends State<GameStartSettings> {
  bool? compatibility;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((preferences) {
      if (mounted) setState(() {
        compatibility = preferences.getBool(graphicsKey(widget.version)) ?? false;
      });
    });
  }

  Future<void> select(bool value) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setBool(graphicsKey(widget.version), value)) {
        throw StateError('preference save failed');
      }
      if (mounted) setState(() => compatibility = value);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('图形设置保存失败')),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text('图形设置 · ${widget.version}'),
    subtitle: Text(compatibility == true ? '兼容模式 · 降低渲染分辨率' : (fclBackend ? '自动 · 使用游戏内分辨率设置' : '自动 · 图形窗口初始化失败时尝试兼容模式')),
    onTap: saving || compatibility == null ? null : () async {
      final value = await showDialog<bool>(context: context, builder: (dialog) =>
        SimpleDialog(title: const Text('选择图形模式'), children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(dialog, false), child: const Text('自动')),
          SimpleDialogOption(onPressed: () => Navigator.pop(dialog, true), child: const Text('兼容模式（降低分辨率）')),
        ]),
      );
      if (mounted && value != null) await select(value);
    },
  );
}
