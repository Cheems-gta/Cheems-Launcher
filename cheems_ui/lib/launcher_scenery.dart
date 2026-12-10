import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Bounded backdrop blur: each panel filters only its own clipped area.
class GlassPanel extends StatelessWidget {
  final Widget child;
  final double opacity, radius;
  const GlassPanel({super.key, required this.child, this.opacity=.60, this.radius=14});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX:6, sigmaY:6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha:opacity),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color:Colors.white.withValues(alpha:.68)),
        ),
        child:Material(type: MaterialType.transparency, child: child),
      ),
    ),
  );
}

class LauncherScenery extends StatelessWidget {
  final String scenery;
  final String? wallpaperPath;
  const LauncherScenery({super.key,required this.scenery,this.wallpaperPath});
  @override
  Widget build(BuildContext context) {
    final preset = switch (scenery) {
      'coast' => 'coast',
      'sunrise' => 'sunrise',
      _ => 'meadow',
    };
    final fallback = Image.asset('assets/scenery/$preset.webp', fit: BoxFit.cover,
      width: double.infinity, height: double.infinity,
      errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xffc5ddc4)),
    );
    if(scenery=='custom' && wallpaperPath!=null) {
      return Image.file(File(wallpaperPath!),fit:BoxFit.cover,width:double.infinity,height:double.infinity,errorBuilder:(_,__,___)=>fallback);
    }
    return fallback;
  }
}
