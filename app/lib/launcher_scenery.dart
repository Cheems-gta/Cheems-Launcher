import 'dart:io';
import 'package:flutter/material.dart';

class LauncherScenery extends StatelessWidget {
  final String scenery;
  final String? wallpaperPath;
  const LauncherScenery({super.key,required this.scenery,this.wallpaperPath});
  @override
  Widget build(BuildContext context) {
    final colors=switch(scenery){
      'coast'=>const [Color(0xffd4f4fa),Color(0xfff4ffff),Color(0xff77c2c7),Color(0xff369ba5),Color(0xffc4e5d7)],
      'sunrise'=>const [Color(0xffffdcb3),Color(0xfffff5dc),Color(0xffcfba94),Color(0xff839e75),Color(0xffe0d9ae)],
      _=>const [Color(0xffc6eaf7),Color(0xfff4fbdf),Color(0xff90c8ab),Color(0xff529776),Color(0xffa7d39b)],
    };
    final fallback=CustomPaint(painter:_SceneryPainter(colors),size:Size.infinite);
    if(scenery=='custom' && wallpaperPath!=null) {
      return Image.file(File(wallpaperPath!),fit:BoxFit.cover,width:double.infinity,height:double.infinity,errorBuilder:(_,__,___)=>fallback);
    }
    return fallback;
  }
}
class _SceneryPainter extends CustomPainter {
  final List<Color> colors;
  const _SceneryPainter(this.colors);
  @override
  void paint(Canvas canvas,Size size) {
    final w=size.width,h=size.height;
    final rect=Offset.zero & size;
    canvas.drawRect(rect,Paint()..shader=LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:colors.take(2).toList()).createShader(rect));
    canvas.drawCircle(Offset(w*.81,h*.23),h*.115,Paint()..color=const Color(0xfffff5ce));
    final cloud=Paint()..color=Colors.white.withValues(alpha:.72);
    for(final x in [.16,.43,.91]){
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w*x,h*.18,w*.13,h*.065),Radius.circular(h*.04)),cloud);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w*(x+.035),h*.145,w*.05,h*.075),Radius.circular(h*.04)),cloud);
    }
    void hills(Color color,List<double> heights){
      final p=Path()..moveTo(0,h*heights.first);
      for(var i=1;i<heights.length;i++) {
        final x=w*i/(heights.length-1);
        final previous=w*(i-1)/(heights.length-1);
        p.cubicTo((x+previous)/2,h*heights[i-1],(x+previous)/2,h*heights[i],x,h*heights[i]);
      }
      p.lineTo(w,h);p.lineTo(0,h);p.close();
      canvas.drawPath(p,Paint()..color=color);
    }
    hills(colors[2],[.66,.43,.63,.39,.61]);
    hills(colors[3],[.81,.65,.78,.55,.73]);
    hills(colors[4],[.91,.79,.88,.72,.85]);
  }
  @override
  bool shouldRepaint(covariant _SceneryPainter oldDelegate)=>oldDelegate.colors!=colors;
}
