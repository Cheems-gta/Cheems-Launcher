import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import 'launcher_scenery.dart';

const _white = Color(0xfff7fbfc);
const _muted = Color(0xffaec3c9);

/// The default scene is drawn at the physical resolution of the screen.
/// Saved landscapes and photos stay in their existing asset pipeline.
class ConsoleBackground extends StatelessWidget {
  final String scenery;
  final String? wallpaperPath;
  const ConsoleBackground({super.key, required this.scenery, this.wallpaperPath});
  @override
  Widget build(BuildContext context) => RepaintBoundary(
      child: scenery == 'ridge'
          ? const CustomPaint(painter: _Ridge())
          : Stack(fit: StackFit.expand, children: [
              LauncherScenery(scenery: scenery, wallpaperPath: wallpaperPath),
              const DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xb5081920), Color(0x85132528), Color(0x43102427)]))),
            ]));
}

class _Ridge extends CustomPainter {
  const _Ridge();
  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawRect(
        area,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment(.8, 1),
              colors: [Color(0xff233a3e), Color(0xff121c24)]).createShader(area));
    canvas.scale(size.width / 1248, size.height / 568);
    final back = Path()
      ..moveTo(0, 339)
      ..lineTo(154, 165)
      ..lineTo(301, 257)
      ..lineTo(433, 113)
      ..lineTo(607, 295)
      ..lineTo(798, 147)
      ..lineTo(1006, 269)
      ..lineTo(1248, 130)
      ..lineTo(1248, 568)
      ..lineTo(0, 568)
      ..close();
    canvas.drawPath(
        back,
        Paint()
          ..shader = const LinearGradient(colors: [Color(0xff2e4549), Color(0xff293940)])
              .createShader(const Rect.fromLTWH(0, 0, 1248, 568)));
    final front = Path()
      ..moveTo(0, 434)
      ..lineTo(174, 303)
      ..lineTo(346, 382)
      ..lineTo(555, 225)
      ..lineTo(728, 382)
      ..lineTo(936, 269)
      ..lineTo(1248, 347)
      ..lineTo(1248, 568)
      ..lineTo(0, 568)
      ..close();
    canvas.drawPath(front, Paint()..color = const Color(0xd934534e));
  }

  @override
  bool shouldRepaint(_Ridge oldDelegate) => false;
}

class ConsoleNav extends StatelessWidget {
  final int page;
  final ValueChanged<int>? navigate;
  final VoidCallback? downloads, settings, account;
  final String? player;
  final bool activeDownload;
  const ConsoleNav(
      {super.key,
      required this.page,
      this.navigate,
      this.downloads,
      this.settings,
      this.account,
      this.player,
      this.activeDownload = false});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        final scale = math.min(w / 1248, box.maxHeight / 88).clamp(.62, 1.4);
        final size = (52 * scale).clamp(40.0, 68.0);
        final compact = w < 710;
        final iconWidth = math.min(size, w * .105);
        Widget action(String tip, Widget icon, VoidCallback? press) => SizedBox(
            width: iconWidth,
            height: size,
            child: Semantics(
                label: tip,
                button: true,
                child: IconButton(
                    tooltip: tip,
                    onPressed: press,
                    padding: EdgeInsets.zero,
                    icon: icon,
                    iconSize: 32 * scale,
                    color: const Color(0xffc8d5d6),
                    disabledColor: _muted)));
        const tabs = ['主页', '我的游戏', '资源中心', '联机'];
        return Padding(
            padding: EdgeInsets.symmetric(horizontal: w * .034),
            child: Row(children: [
              SizedBox(
                  width: w * (compact ? .142 : .185),
                  child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('CHEEMS',
                              style: TextStyle(
                                  color: _white, fontSize: 24 * scale, fontWeight: FontWeight.w800))))),
              Expanded(
                  child: Center(
                      child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: 590 * scale),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            for (int i = 0; i < tabs.length; i++)
                              Expanded(
                                  child: Semantics(
                                      selected: i == page,
                                      button: true,
                                      child: InkWell(
                                          onTap: navigate == null ? null : () => navigate!(i),
                                          borderRadius: BorderRadius.circular(12),
                                          child: Stack(alignment: Alignment.center, children: [
                                            Padding(
                                                padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 6),
                                                child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: Text(tabs[i],
                                                        maxLines: 1,
                                                        style: TextStyle(
                                                            color: i == page ? _white : _muted,
                                                            fontSize: 22 * scale,
                                                            height: 1.2,
                                                            fontWeight: i == page
                                                                ? FontWeight.w600
                                                                : FontWeight.w400)))),
                                            Positioned(
                                                bottom: box.maxHeight * .17,
                                                child: AnimatedContainer(
                                                    duration: const Duration(milliseconds: 180),
                                                    curve: Curves.easeOutCubic,
                                                    height: math.max(2, 3 * scale),
                                                    width: i == page ? (tabs[i].length * 22 + 14) * scale : 0,
                                                    color: _white)),
                                          ]))))
                          ])))),
              SizedBox(
                  width: math.max(3 * iconWidth, w * (compact ? .242 : .153)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    action(
                        '下载任务',
                        Badge(
                            isLabelVisible: activeDownload,
                            child: const Icon(Icons.notifications_none_rounded)),
                        downloads),
                    action('全局设置', Icon(page == 4 ? Icons.settings : Icons.wb_sunny_outlined), settings),
                    action(
                        player == null ? '玩家账号' : '玩家账号 · $player',
                        ClipRRect(
                            borderRadius: BorderRadius.circular(9 * scale),
                            child: CustomPaint(size: Size.square(40 * scale), painter: const _Avatar())),
                        account),
                  ])),
            ]));
      });
}

class _Avatar extends CustomPainter {
  const _Avatar();
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 10, s.height / 10);
    final p = Paint()..isAntiAlias = false;
    c.drawRect(const Rect.fromLTWH(0, 0, 10, 10), p..color = const Color(0xffbda78c));
    c.drawRect(const Rect.fromLTWH(0, 0, 10, 2.8), p..color = const Color(0xff654b3a));
    for (final x in [2.0, 6.0]) {
      c.drawRect(Rect.fromLTWH(x, 4.5, 2, 1.6), p..color = const Color(0xff425569));
    }
  }

  @override
  bool shouldRepaint(_Avatar oldDelegate) => false;
}

class ConsoleHero extends StatelessWidget {
  final String version, status;
  final bool ready;
  final Widget start;
  final VoidCallback? switchGame, skin, bedrock, controls, instance;
  const ConsoleHero(
      {super.key,
      required this.version,
      required this.status,
      required this.ready,
      required this.start,
      this.switchGame,
      this.skin,
      this.bedrock,
      this.controls,
      this.instance});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, b) {
        final w = b.maxWidth, h = b.maxHeight;
        final s = math.min(w / 1248, h / 480).clamp(.56, 1.5);
        final left = w * .039;
        final buttonHeight = (67 * s).clamp(40.0, 86.0);
        final tileWidth = math.min(200 * s, (w - 2 * left - 48 * s) / 4);
        final radius = BorderRadius.circular(12 * s);
        Widget line(String value, double font, Color color, [FontWeight weight = FontWeight.w400]) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                maxLines: 1,
                style: TextStyle(
                    fontSize: font * s,
                    height: 1.15,
                    color: color,
                    fontWeight: weight,
                    shadows: const [Shadow(blurRadius: 9, color: Color(0x28000000))])));
        Widget glass(String label, VoidCallback? tap, {bool secondary = false}) => SizedBox(
            width: secondary ? 192 * s : tileWidth,
            height: buttonHeight,
            child: ClipRRect(
                borderRadius: radius,
                child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 7, sigmaY: 7),
                    child: Material(
                        color: secondary ? const Color(0x24ffffff) : const Color(0xb90f2025),
                        shape: RoundedRectangleBorder(
                            borderRadius: radius, side: const BorderSide(color: Color(0x47c7d5d5), width: 1.3)),
                        child: InkWell(
                            onTap: tap,
                            child: Center(
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 5),
                                    child: line(label, 21, tap == null ? _muted : _white))))))));
        final content =
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          line('当前游戏 · Java 版', 19, const Color(0xffc3d4d4)),
          SizedBox(height: 10 * s),
          line('Minecraft', 58, _white, FontWeight.w800),
          SizedBox(height: 11 * s),
          line(version, 24, const Color(0xffd0dddd)),
          SizedBox(height: 15 * s),
          Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 3 * s),
            Icon(Icons.circle, size: 11 * s, color: ready ? const Color(0xff99d08c) : const Color(0xffedca8b)),
            SizedBox(width: 11 * s),
            Flexible(child: line(status, 17, const Color(0xffc6dbc6))),
          ]),
          SizedBox(height: 21 * s),
          Row(children: [
            SizedBox(
                width: math.min(269 * s, w * .47),
                height: buttonHeight,
                child: DecoratedBox(
                    decoration: BoxDecoration(borderRadius: radius, boxShadow: const [
                      BoxShadow(color: Color(0x16000000), blurRadius: 16, offset: Offset(0, 5))
                    ]),
                    child: FilledButtonTheme(
                        data: FilledButtonThemeData(
                            style: FilledButton.styleFrom(
                                padding: EdgeInsets.symmetric(horizontal: 10 * s),
                                backgroundColor: const Color(0xffe5eee9),
                                foregroundColor: const Color(0xff162822),
                                disabledBackgroundColor: const Color(0x75dcebe5),
                                disabledForegroundColor: const Color(0xb51a2928),
                                iconSize: 24 * s,
                                textStyle: Theme.of(context)
                                    .textTheme
                                    .labelLarge!
                                    .copyWith(fontSize: 23 * s, fontWeight: FontWeight.bold),
                                shape: RoundedRectangleBorder(borderRadius: radius))),
                        child: start))),
            SizedBox(width: 16 * s),
            glass('切换版本', switchGame, secondary: true),
          ]),
          SizedBox(height: 37 * s),
          Row(children: [
            glass('皮肤', skin),
            SizedBox(width: 16 * s),
            glass('基岩版', bedrock),
            SizedBox(width: 16 * s),
            glass('控制布局', controls),
            SizedBox(width: 16 * s),
            glass('实例设置', instance)
          ]),
        ]);
        return Padding(
            padding: EdgeInsets.fromLTRB(left, 0, left, 34 * s),
            child: Align(alignment: Alignment.bottomLeft, child: SingleChildScrollView(child: content)));
      });
}
