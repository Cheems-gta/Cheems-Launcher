import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'catalog.dart';
import 'build_info.dart';
import 'controls_editor.dart';
import 'version_details_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid || Platform.isIOS) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight,
    ]);
  }
  runApp(const CheemsApp());
}
class CheemsApp extends StatelessWidget {
  const CheemsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Cheems Launcher', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff82b7ff), brightness: Brightness.dark),
      scaffoldBackgroundColor: const Color(0xff101722)),
    home: const LauncherHome());
}
class LauncherHome extends StatefulWidget {
  const LauncherHome({super.key});
  @override
  State<LauncherHome> createState() => _LauncherHomeState();
}
class _LauncherHomeState extends State<LauncherHome> {
  int page = 0;
  String query = '';
  final searchController = TextEditingController();
  bool releasesOnly = true;
  GameVersion? selected;
  Catalog? catalog;
  String? error;
  bool loading = true;
  @override
  void initState() { super.initState(); refresh(); }
  Future<void> refresh() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await fetchCatalog();
      if (!mounted) return;
      setState(() { catalog = result; loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { error = '无法获取官方版本列表，请检查网络后重试。'; loading = false; });
    }
  }
  @override
  void dispose() { searchController.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 600 || MediaQuery.orientationOf(context) == Orientation.landscape;
    final body = SafeArea(child: Padding(padding: EdgeInsets.all(wide ? 12 : 16), child: switch(page) {
      0 => home(), 1 => versions(), _ => settings(),
    }));
    const destinations = [NavigationDestination(icon: Icon(Icons.home_outlined), label: '主页'),
      NavigationDestination(icon: Icon(Icons.layers_outlined), label: '版本'),
      NavigationDestination(icon: Icon(Icons.settings_outlined), label: '设置')];
    return Scaffold(resizeToAvoidBottomInset: false, appBar: AppBar(title: const Text('Cheems Launcher · v$launcherVersion'), actions: [
      IconButton(onPressed: loading ? null : refresh, tooltip: '刷新版本', icon: const Icon(Icons.refresh))]),
      body: wide ? Row(children: [NavigationRail(selectedIndex: page, onDestinationSelected: (i) => setState(() => page = i),
        labelType: NavigationRailLabelType.all, destinations: const [
          NavigationRailDestination(icon: Icon(Icons.home_outlined), label: Text('主页')),
          NavigationRailDestination(icon: Icon(Icons.layers_outlined), label: Text('版本')),
          NavigationRailDestination(icon: Icon(Icons.settings_outlined), label: Text('设置'))]), const VerticalDivider(width: 1), Expanded(child: body)]) : body,
      bottomNavigationBar: wide ? null : NavigationBar(selectedIndex: page, destinations: destinations, onDestinationSelected: (i) => setState(() => page = i)));
  }
  void openDetails(GameVersion version) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VersionDetailsPage(version: version)));
  GameVersion? get defaultVersion {
    if (selected != null) return selected;
    final current = catalog;
    if (current == null) return null;
    for (final version in current.versions) {
      if (version.id == current.release) return version;
    }
    return null;
  }
  Widget home() {
    final current = defaultVersion;
    final primary = Card(
      color: const Color(0xff203d56),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          const Text('MINECRAFT JAVA EDITION', style: TextStyle(fontSize: 12, letterSpacing: 1.2, color: Color(0xffa7d6ff))),
          const SizedBox(height: 6),
          const Text('游戏安装中心', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(current == null ? '请先选择游戏版本' : '当前版本：${current.id}'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: current == null ? () => setState(() => page=1) : () { setState(() => selected=current); openDetails(current); },
            icon: const Icon(Icons.download),
            label: Text(current == null ? '选择要下载的版本' : '下载游戏文件'),
          ),
          TextButton.icon(onPressed: () => setState(() => page=1), icon: const Icon(Icons.layers_outlined), label: const Text('切换游戏版本')),
        ],
      )),
    );
    final summary = Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        const Text('安装内容', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('• 官方客户端与版本配置\n• 游戏纹理、音效等资源\n• 通用 Java 依赖库'),
        const SizedBox(height: 8),
        Text('最新正式版：${catalog?.release ?? (loading ? "加载中" : "未获取")}'),
        if(error!=null) Text(error!),
        const SizedBox(height: 8),
        const Text('Java 运行层、图形渲染及正版登录尚未接入。下载数据后暂不能启动游戏。', style: TextStyle(fontSize: 12)),
      ],
    )));
    return LayoutBuilder(builder: (context, limits) => ListView(children: [
      if (limits.maxWidth >= 480)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 6, child: primary), Expanded(flex: 5, child: summary),
        ])
      else ...[primary, summary],
      const SizedBox(height: 8),
      Text('v$launcherVersion · build $shortBuildSha · 非官方项目', style: const TextStyle(fontSize: 12)),
    ]));
  }
  Widget versions() {
    final list = catalog?.search(query, releasesOnly) ?? [];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('游戏版本', style: Theme.of(context).textTheme.headlineSmall), const SizedBox(height: 12),
      TextField(onChanged: (value) => setState(() => query = value), controller: searchController, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: '搜索版本号', border: OutlineInputBorder())),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('仅显示正式版'), value: releasesOnly, onChanged: (v) => setState(() => releasesOnly = v)),
      if (loading) const LinearProgressIndicator(),
      if (error != null) TextButton(onPressed: refresh, child: Text('$error 点击重试')),
      Expanded(child: list.isEmpty ? Center(child: Text(loading ? '正在加载' : '暂无匹配版本')) : ListView.builder(itemCount: list.length, itemBuilder: (context, i) {
        final v = list[i]; return Card(child: ListTile(leading: Icon(v.kind == 'release' ? Icons.inventory_2_outlined : Icons.science_outlined), title: Text(v.id), subtitle: Text(v.kind), trailing: IconButton(tooltip: '版本详情与下载', icon: Icon(selected?.id == v.id ? Icons.check_circle : Icons.chevron_right), onPressed: () { setState(() => selected = v); openDetails(v); }), onTap: () { setState(() => selected = v); openDetails(v); }));
      }))]);
  }
  Widget settings() => ListView(children: [const Text('关于 Cheems Launcher', style: TextStyle(fontSize: 24)), const SizedBox(height: 16),
    ListTile(title: const Text('构建版本'), subtitle: Text('v$launcherVersion · $shortBuildSha')),
    ListTile(title: const Text('当前屏幕方向'), subtitle: Text(MediaQuery.orientationOf(context) == Orientation.landscape ? '横屏' : '竖屏（系统未应用横屏请求）')),
    const ListTile(title: Text('目标平台'), subtitle: Text('Windows / Android / Linux / iOS / iPadOS / macOS')),
    const ListTile(title: Text('当前阶段'), subtitle: Text('官方游戏文件下载；尚不能启动游戏')),
    const ListTile(title: Text('账号'), subtitle: Text('正版微软账号登录待开发')),
    ListTile(leading: const Icon(Icons.gamepad_outlined), title: const Text('虚拟按键编辑器'), subtitle: const Text('自定义方框、文字与布局'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ControlsEditor())))]);
}
