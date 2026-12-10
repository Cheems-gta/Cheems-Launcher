import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const fclBackend = false;
const fclChannel = MethodChannel('win.cheems/fcl');
const modLoaders = {
  'fabric': 'Fabric',
  'forge': 'Forge',
  'neoforge': 'NeoForge',
  'quilt': 'Quilt',
  'legacyfabric': 'Legacy Fabric',
  'liteloader': 'LiteLoader',
  'cleanroom': 'Cleanroom',
};
final cheemsNavigator = GlobalKey<NavigatorState>();
ValueChanged<String>? fclProgress;
final _installProgress = StreamController<Map<String, Object?>>.broadcast();
Stream<Map<String, Object?>> get fclInstallProgress => _installProgress.stream;

void listenToFcl() {
  fclChannel.setMethodCallHandler((call) async {
    if (call.method == 'progress') {
      final stage = call.arguments as String;
      fclProgress?.call(switch (stage) {
        'launch.state.version' => '读取版本配置',
        'launch.state.mods' => '检查模组',
        'launch.state.java' => '选择 Java',
        'launch.state.dependencies' => '补全游戏文件',
        'launch.state.logging_in' => '准备账号',
        'launch.state.waiting_launching' => '正在启动 Minecraft',
        _ => stage,
      });
    } else if (call.method == 'installProgress') {
      _installProgress.add(Map<String, Object?>.from(call.arguments as Map));
    } else if (call.method == 'choice') {
      final context = cheemsNavigator.currentContext;
      if (context == null) return 0;
      final arguments = Map<Object?, Object?>.from(call.arguments as Map);
      final buttons = (arguments['buttons'] as List).cast<String>();
      return await showDialog<int>(
        context: context,
        barrierDismissible: false,
        builder: (dialog) => AlertDialog(
          content: SingleChildScrollView(child: Text(arguments['message'] as String)),
          actions: [
            for (var index = 0; index < buttons.length; index++)
              TextButton(onPressed: () => Navigator.pop(dialog, index), child: Text(buttons[index])),
          ],
        ),
      ) ?? 0;
    }
    return null;
  });
}

class FclSetup extends StatefulWidget {
  final Widget child;
  const FclSetup({super.key, required this.child});

  @override
  State<FclSetup> createState() => _FclSetupState();
}

class _FclSetupState extends State<FclSetup> with WidgetsBindingObserver {
  bool ready = false;
  bool accepted = false;
  bool loading = true;
  String? error;
  Map<String, String> documents = const {};
  bool privacy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !ready) refresh();
  }

  Future<void> refresh() async {
    try {
      final status = await fclChannel.invokeMapMethod<String, bool>('status') ?? {};
      final hasAccepted = status['legalAccepted'] == true;
      final storage = status['storageGranted'] == true;
      final text = hasAccepted
          ? <String, String>{}
          : await fclChannel.invokeMapMethod<String, String>('legal') ?? {};
      if (!mounted) return;
      setState(() {
        loading = false;
        accepted = hasAccepted;
        ready = hasAccepted && storage;
        documents = text;
        error = null;
      });
    } on PlatformException catch (failure) {
      if (mounted) setState(() { loading = false; error = '初始化失败（${failure.code}）'; });
    }
  }

  Future<void> proceed(String method) async {
    try {
      await fclChannel.invokeMethod<void>(method);
      await refresh();
    } on PlatformException catch (failure) {
      if (mounted) setState(() => error = '无法继续（${failure.code}）');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ready) return widget.child;
    return Scaffold(
      appBar: AppBar(title: const Text('Cheems Launcher')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    if (error != null) ...[
                      Text(error!),
                      TextButton(onPressed: refresh, child: const Text('重试')),
                    ] else if (accepted) ...[
                      const Expanded(child: Center(child: Text('Cheems 需要存储权限来读取和管理 Minecraft 游戏文件。'))),
                      FilledButton(onPressed: () => proceed('storage'), child: const Text('打开系统设置')),
                    ] else ...[
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('用户协议')),
                          ButtonSegment(value: true, label: Text('隐私政策')),
                        ],
                        selected: {privacy},
                        onSelectionChanged: (selection) => setState(() => privacy = selection.first),
                      ),
                      Expanded(child: SingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: SelectableText(documents[privacy ? 'PRIVACY_POLICY' : 'EULA'] ?? ''),
                      )),
                      Wrap(spacing: 8, children: [
                        TextButton(onPressed: SystemNavigator.pop, child: const Text('退出')),
                        FilledButton(
                          onPressed: documents.length == 2 ? () => proceed('accept') : null,
                          child: const Text('同意并继续'),
                        ),
                      ]),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
