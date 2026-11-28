import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'catalog.dart';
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
    final body = SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: switch(page) {
      0 => home(), 1 => versions(), _ => settings(),
    }));
    const destinations = [NavigationDestination(icon: Icon(Icons.home_outlined), label: '主页'),
      NavigationDestination(icon: Icon(Icons.layers_outlined), label: '版本'),
      NavigationDestination(icon: Icon(Icons.settings_outlined), label: '设置')];
    return Scaffold(resizeToAvoidBottomInset: false, appBar: AppBar(title: const Text('Cheems Launcher'), actions: [
      IconButton(onPressed: loading ? null : refresh, tooltip: '刷新版本', icon: const Icon(Icons.refresh))]),
      body: wide ? Row(children: [NavigationRail(selectedIndex: page, onDestinationSelected: (i) => setState(() => page = i),
        labelType: NavigationRailLabelType.all, destinations: const [
          NavigationRailDestination(icon: Icon(Icons.home_outlined), label: Text('主页')),
          NavigationRailDestination(icon: Icon(Icons.layers_outlined), label: Text('版本')),
          NavigationRailDestination(icon: Icon(Icons.settings_outlined), label: Text('设置'))]), const VerticalDivider(width: 1), Expanded(child: body)]) : body,
      bottomNavigationBar: wide ? null : NavigationBar(selectedIndex: page, destinations: destinations, onDestinationSelected: (i) => setState(() => page = i)));
  }
  void openDetails(GameVersion version) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VersionDetailsPage(version: version)));
  Widget home() => ListView(children: [
    Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
      gradient: const LinearGradient(colors: [Color(0xff234b72), Color(0xff17263c)])), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.terrain, size: 42, color: Color(0xffb8dbff)), const SizedBox(height: 16),
      const Text('你的方块世界', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8), const Text('Minecraft: Java Edition · 开发预览 0.1.3'), const SizedBox(height: 24),
      Text(selected == null ? '尚未选择游戏版本' : '已选择：${selected!.id}'), const SizedBox(height: 12),
      FilledButton.icon(onPressed: () => setState(() => page = 1), icon: const Icon(Icons.layers), label: const Text('选择版本')),
      if (selected != null) TextButton.icon(onPressed: () => openDetails(selected!), icon: const Icon(Icons.download), label: const Text('版本详情与游戏文件下载')),
      const SizedBox(height: 8), const Text('游戏启动与正版登录尚未实现。') ])),
    const SizedBox(height: 16), Card(child: ListTile(leading: const Icon(Icons.public), title: const Text('官方正式版'), subtitle: Text(catalog?.release ?? (loading ? '正在读取…' : '未获取')))),
    Card(child: ListTile(leading: const Icon(Icons.science_outlined), title: const Text('官方快照版'), subtitle: Text(catalog?.snapshot ?? '未获取'))),
    if (error != null) Text(error!), const SizedBox(height: 16), const Text('非官方项目，与 Mojang / Microsoft 无关联。')]);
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
    const ListTile(title: Text('目标平台'), subtitle: Text('Windows / Android / Linux / iOS / iPadOS / macOS')),
    const ListTile(title: Text('当前阶段'), subtitle: Text('官方游戏文件下载；尚不能启动游戏')),
    const ListTile(title: Text('账号'), subtitle: Text('正版微软账号登录待开发')),
    ListTile(leading: const Icon(Icons.gamepad_outlined), title: const Text('虚拟按键编辑器'), subtitle: const Text('自定义方框、文字与布局'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ControlsEditor())))]);
}
