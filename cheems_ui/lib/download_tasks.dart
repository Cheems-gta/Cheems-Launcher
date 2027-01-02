import 'package:flutter/material.dart';

/// Session-only presentation of events from existing foreground installers.
/// No parallel downloader and no URLs, user files or credentials are persisted.
class DownloadTask {
  final String label;
  DownloadTask(this.label);
  double? fraction;
  String stage = '准备下载';
  bool active = true;
  bool failed = false;
  void report(String status, [double? value]) {
    if (!active) return;
    stage = status;
    fraction = value?.clamp(0.0, 1.0).toDouble();
    DownloadTasks._publish();
  }

  void finish({bool success = true}) {
    if (!active) return;
    active = false;
    failed = !success;
    stage = success ? '已完成' : '未完成';
    fraction = success ? 1 : null;
    DownloadTasks._publish();
  }
}

class DownloadTasks extends StatelessWidget {
  const DownloadTasks({super.key});
  static final items = ValueNotifier<List<DownloadTask>>(const []);
  static DownloadTask begin(String label) {
    final task = DownloadTask(label);
    items.value = [
      task,
      ...items.value.where((t) => t.active),
      ...items.value.where((t) => !t.active).take(19)
    ];
    return task;
  }

  static void _publish() => items.value = List.of(items.value);
  static Future<void> open(BuildContext context) =>
      showDialog<void>(context: context, builder: (context) => const DownloadTasks());

  @override
  Widget build(BuildContext context) => AlertDialog(
      title: const Text('下载任务'),
      scrollable: true,
      content: SizedBox(
          width: 440,
          child: ValueListenableBuilder(
              valueListenable: items,
              builder: (_, list, child) => list.isEmpty
                  ? const Text('本次打开启动器后暂无下载任务')
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      for (final task in list)
                        ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(task.label),
                            leading: Icon(task.active
                                ? Icons.downloading
                                : task.failed
                                    ? Icons.error_outline
                                    : Icons.check_circle_outline),
                            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(task.stage),
                              if (task.active) LinearProgressIndicator(value: task.fraction)
                            ]),
                            trailing: task.fraction == null ? null : Text('${(100 * task.fraction!).floor()}%'))
                    ]))),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('关闭'))]);
}
