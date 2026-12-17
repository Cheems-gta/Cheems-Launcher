import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ErrorHistoryPage extends StatefulWidget {
  const ErrorHistoryPage({super.key});

  @override
  State<ErrorHistoryPage> createState() => _ErrorHistoryPageState();
}

class _ErrorHistoryPageState extends State<ErrorHistoryPage> {
  static const channel = MethodChannel('win.cheems/game');
  List<({String time, String summary})> entries = [];
  bool busy = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool clear = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final data = await channel.invokeListMethod<dynamic>(
        clear ? 'clearErrorHistory' : 'errorHistory',
      );
      if (!mounted) return;
      entries = [
        for (final item in data ?? const [])
          if (item case {'time': int time, 'summary': String summary})
            (time: DateTime.fromMillisecondsSinceEpoch(time).toString().split('.').first,
             summary: summary),
      ];
      failed = false;
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> confirmClear() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('清空报错记录？'),
        content: const Text('仅删除本机的报错记录，保留游戏、存档和 Mod。此操作无法撤销。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('确认清空')),
        ],
      ),
    );
    if (yes == true && mounted) await load(clear: true);
  }

  Future<void> details(String time, String summary) async {
    final copy = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        scrollable: true,
        title: Text(time, style: Theme.of(dialog).textTheme.titleMedium),
        content: SizedBox(width: 540, child: SelectableText(summary)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('关闭')),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialog, true),
            icon: const Icon(Icons.copy_rounded),
            label: const Text('复制记录'),
          ),
        ],
      ),
    );
    if (copy != true || !mounted) return;
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: '$time\n$summary'));
      message = '已复制这条报错记录';
    } catch (_) {
      message = '复制失败，请长按文字手动复制';
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('报错记录'), actions: [
        IconButton(tooltip: '刷新', onPressed: busy ? null : () => load(),
          icon: const Icon(Icons.refresh)),
        if (!failed && entries.isNotEmpty)
          TextButton.icon(onPressed: busy ? null : confirmClear,
            icon: const Icon(Icons.delete_outline), label: const Text('清空')),
      ]),
      body: SafeArea(
        child: busy ? const Center(child: CircularProgressIndicator())
          : failed ? Center(child: TextButton(onPressed: () => load(), child: const Text('无法访问报错记录，点此重试')))
          : entries.isEmpty ? const Center(child: Text('暂无报错记录'))
          : ListView.separated(
              itemCount: entries.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, index) {
                final item = entries[index];
                final lines = item.summary.split('\n');
                final instance = lines.where((s) => s.startsWith('游戏实例 · ')).firstOrNull;
                return ListTile(
                  leading: const Icon(Icons.error_outline_rounded),
                  title: Text(lines.first, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text([item.time, if (instance != null) instance].join('   ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => details(item.time, item.summary),
                );
              },
            ),
      ),
    );
  }
}
