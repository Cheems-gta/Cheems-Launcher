import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'fcl_backend.dart';
import 'modrinth_client.dart';

const _shaderComponents = {
  'iris': 'Iris',
  'oculus': 'Oculus',
  'optifine': 'OptiFine',
};

const _apiComponents = {
  'fabric-api': 'Fabric API',
  'quilt-api': 'Quilt API',
  'legacyfabric-api': 'Legacy Fabric API',
};

class ComponentInstallPage extends StatefulWidget {
  const ComponentInstallPage({
    super.key,
    required this.game,
    this.initial = const {},
  });

  final String game;
  final Map<String, String> initial;

  @override
  State<ComponentInstallPage> createState() => _ComponentInstallPageState();
}

class _ComponentInstallPageState extends State<ComponentInstallPage> {
  final client = ModrinthClient();
  late final selected = Map<String, String>.of(widget.initial);
  final engineVersions = <String, ModJson>{};
  Map<String, String> conflicts = {};
  bool busy = true;
  bool installing = false;
  bool validated = false;
  String? message;
  double? progress;

  @override
  void initState() {
    super.initState();
    updateCompatibility();
  }

  @override
  void dispose() {
    client.close();
    super.dispose();
  }

  String get game => widget.game;

  String describe(Object failure) => switch (failure) {
    PlatformException() => failure.message ?? failure.code,
    FormatException() => failure.message,
    HttpException() => failure.message,
    _ => failure.toString(),
  };

  Future<void> updateCompatibility() async {
    setState(() {
      busy = true;
      validated = false;
      message = null;
    });
    try {
      final result = await fclChannel.invokeMapMethod<String, String>(
        'componentCompatibility',
        {'game': game, 'components': selected},
      );
      if (mounted)
        setState(() {
          conflicts = result ?? {};
          validated = true;
        });
    } catch (failure) {
      if (mounted) setState(() => message = '兼容性检查失败：${describe(failure)}');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> remove(String id) async {
    selected.remove(id);
    engineVersions.remove(id);
    await updateCompatibility();
  }

  Future<void> selectVersion(String id, String label) async {
    final engine = id == 'iris' || id == 'oculus';
    setState(() {
      busy = true;
      message = null;
    });
    try {
      List<String> versions;
      Map<String, ModJson> engineChoices = {};
      if (engine) {
        final baseLoader = selected.keys.firstWhere(modLoaders.containsKey);
        final available = await client.jsonGet(
          modrinthVersions(id, game, baseLoader),
        ) as List;
        engineChoices = {
          for (final version in available.cast<ModJson>())
            if (isCompatibleModVersion(version, game, baseLoader) &&
                primaryModFile(version) != null)
              version['id'] as String: version,
        };
        versions = engineChoices.keys.toList();
      } else {
        versions =
            await fclChannel.invokeListMethod<String>('loaderVersions', {
              'version': game,
              'loader': id,
            }) ??
            [];
      }
      if (!mounted) return;
      if (versions.isEmpty) {
        setState(() => message = '$label 没有适用于 Minecraft $game 和当前选择的版本。');
        return;
      }
      final choice = await showDialog<String>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text('选择 $label 版本'),
          content: SizedBox(
            width: 400,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: versions.length,
              itemBuilder: (context, index) {
                final version = versions[index];
                final details = engineChoices[version];
                return ListTile(
                  title: Text(details?['version_number'] as String? ?? version),
                  subtitle:
                      details != null && details['version_type'] != 'release'
                      ? const Text('测试版')
                      : null,
                  onTap: () => Navigator.pop(dialog, version),
                );
              },
            ),
          ),
        ),
      );
      if (choice == null || !mounted) return;
      selected[id] = choice;
      final details = engineChoices[choice];
      if (details != null) engineVersions[id] = details;
      await updateCompatibility();
    } catch (failure) {
      if (mounted)
        setState(() => message = '$label 版本读取失败：${describe(failure)}');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> install() async {
    if (busy ||
        installing ||
        !validated ||
        selected.keys.any(conflicts.containsKey))
      return;
    setState(() {
      installing = true;
      message = '正在准备安装…';
      progress = null;
    });
    try {
      final paths = <String>[];
      for (final engine in engineVersions.values) {
        final loader = selected.keys.firstWhere(modLoaders.containsKey);
        final plan = await client.dependencyTree(engine, game, loader);
        for (var index = 0; index < plan.length; index++) {
          final version = plan[index];
          final item = primaryModFile(version)!;
          setState(() => message = '正在下载并校验 ${item['filename']}');
          final file = await client.download(version, item, (value) {
            if (mounted)
              setState(() => progress = (index + value) / plan.length);
          });
          paths.add(file.path);
        }
      }
      setState(() {
        message = '正在安装 Minecraft、加载器与组件…';
        progress = null;
      });
      final instance = await fclChannel.invokeMethod<String>(
        'installComponents',
        {'version': game, 'components': selected, 'files': paths},
      );
      if (instance == null) throw StateError('未返回已安装实例');
      if (!mounted) return;
      // Allow the route to return the instance after the installation has finished.
      setState(() => installing = false);
      Navigator.of(context).pop(instance);
    } catch (failure) {
      if (mounted) setState(() => message = '安装失败：${describe(failure)}');
    } finally {
      if (mounted) setState(() => installing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final disabled = busy || installing;
    return PopScope(
      canPop: !installing,
      child: Scaffold(
        appBar: AppBar(title: Text('安装组件 · $game')),
        body: SafeArea(
          child: Column(
            children: [
              if (disabled)
                LinearProgressIndicator(value: installing ? progress : null),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                  child: Text(message!),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                  children: [
                    section(context, '模组加载器', modLoaders),
                    section(context, '光影与图形组件', _shaderComponents),
                    section(context, '配套 API', _apiComponents),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: FilledButton.icon(
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('安装所选组件'),
                  onPressed:
                      disabled ||
                          !validated ||
                          selected.isEmpty ||
                          selected.keys.any(conflicts.containsKey)
                      ? null
                      : install,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget section(
    BuildContext context,
    String title,
    Map<String, String> items,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(title, style: theme.textTheme.titleMedium),
          ),
          LayoutBuilder(
            builder: (context, box) {
              final width = box.maxWidth >= 670
                  ? (box.maxWidth - 12) / 2
                  : box.maxWidth;
              return Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  for (final entry in items.entries)
                    SizedBox(
                      width: width,
                      child: componentTile(entry.key, entry.value),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget componentTile(String id, String label) {
    final compatibility = conflicts[id];
    final version = selected[id];
    final displayed =
        engineVersions[id]?['version_number'] as String? ?? version;
    final colors = Theme.of(context).colorScheme;
    return Card.filled(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: Icon(
          version != null
              ? Icons.check_circle_outline
              : compatibility == null
              ? Icons.add_circle_outline
              : Icons.block,
          color: compatibility == null ? null : colors.error,
        ),
        title: Text(label),
        subtitle: Text(
          compatibility ?? displayed ?? '选择版本',
          style: TextStyle(color: compatibility == null ? null : colors.error),
        ),
        onTap: busy || installing || compatibility != null || !validated
            ? null
            : () => selectVersion(id, label),
        trailing: version == null
            ? null
            : IconButton(
                icon: const Icon(Icons.close),
                tooltip: '移除 $label',
                onPressed: busy || installing ? null : () => remove(id),
              ),
      ),
    );
  }
}
