import 'dart:io';
import 'dart:math' as math;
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
        child:child,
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
    final fallback=CustomPaint(painter:_LandscapePainter(scenery),size:Size.infinite);
    if(scenery=='custom' && wallpaperPath!=null) {
      return Image.file(File(wallpaperPath!),fit:BoxFit.cover,width:double.infinity,height:double.infinity,errorBuilder:(_,__,___)=>fallback);
    }
    return fallback;
  }
}

/// Original procedural panoramic terrain, not an FCL screenshot or copied asset.
/// Distant horizon and atmospheric layers keep the middle of the screen open.
class _LandscapePainter extends CustomPainter {
  final String scenery;
  const _LandscapePainter(this.scenery);
  @override
  void paint(Canvas canvas,Size size) {
    final w=size.width,h=size.height;
    if(w<=0||h<=0)return;
    final coast=scenery=='coast', warm=scenery=='sunrise';
    final rect=Offset.zero & size;
    final sky=warm?const [Color(0xff82aacc),Color(0xffffdfa9),Color(0xfffdf1ce)]
      :const [Color(0xff5b9fd7),Color(0xffa8d7ee),Color(0xffe6f4ee)];
    canvas.drawRect(rect,Paint()..shader=LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:sky,stops:const [0,.50,.76]).createShader(rect));
    final sun=Offset(w*(warm ? .78 : .82),h*.23);
    canvas.drawCircle(sun,h*.18,Paint()..shader=ui.Gradient.radial(sun,h*.18,[const Color(0xfffff8d8).withValues(alpha:.63),const Color(0xfffff8d8).withValues(alpha:0)]));
    canvas.drawCircle(sun,h*.052,Paint()..color=const Color(0xfffff9dc).withValues(alpha:.94));
    final random=math.Random(2741);
    // Long, soft cloud banks occupy the upper sky, with generous clear space.
    for(var i=0;i<7;i++){
      final cx=w*(.05+i*.17),cy=h*(.08+random.nextDouble()*.19);
      final span=w*(.12+random.nextDouble()*.12);
      for(var j=0;j<5;j++){
        final p=Paint()..color=Colors.white.withValues(alpha:.12+j*.028)
          ..maskFilter=const ui.MaskFilter.blur(ui.BlurStyle.normal,5);
        canvas.drawOval(Rect.fromCenter(center:Offset(cx+span*(j-2)*.18,cy+random.nextDouble()*h*.022),
          width:span*(.58+random.nextDouble()*.3),height:h*(.025+random.nextDouble()*.042)),p);
      }
    }
    void ridge(List<double> heights,Color color,{bool stepped=false}){
      final p=Path()..moveTo(0,h*heights.first);
      for(var i=1;i<heights.length;i++){
        final x=w*i/(heights.length-1);
        if(stepped){p.lineTo(x,h*heights[i-1]);p.lineTo(x,h*heights[i]);}
        else {p.lineTo(x,h*heights[i]);}
      }
      p.lineTo(w,h);p.lineTo(0,h);p.close();
      canvas.drawPath(p,Paint()..color=color);
    }
    ridge([.65,.59,.61,.50,.57,.63,.58,.62,.53,.46,.54,.62,.57,.64],const Color(0xff9bb8c5));
    ridge([.70,.65,.63,.67,.58,.64,.69,.66,.63,.56,.59,.67,.64,.70],const Color(0xff7fa6ac),stepped:true);
    ridge([.76,.70,.74,.67,.71,.76,.73,.76,.70,.64,.68,.74,.70,.75],warm?const Color(0xff9eaa7d):const Color(0xff83ac91),stepped:true);
    final ground=warm?const Color(0xff9eae75):coast?const Color(0xff91bfa3):const Color(0xff8eb77c);
    ridge([.84,.76,.78,.74,.81,.79,.83,.80,.76,.72,.79,.83,.76,.82],ground,stepped:true);
    // River (or coastal inlet) widens into the foreground for a sense of depth.
    final river=Path()..moveTo(w*.57,h*.72)
      ..cubicTo(w*.50,h*.76,w*.62,h*.79,w*.53,h*.84)
      ..cubicTo(w*.44,h*.90,w*.43,h*.95,w*.29,h)
      ..lineTo(w*.67,h)
      ..cubicTo(w*.72,h*.94,w*.57,h*.90,w*.60,h*.84)
      ..cubicTo(w*.66,h*.79,w*.55,h*.76,w*.59,h*.72)..close();
    canvas.drawPath(river,Paint()..shader=LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:const [Color(0xffc1e1e3),Color(0xff4b9bb3),Color(0xff398299)]).createShader(rect));
    // Small blocky grassy terraces on both banks. Foreground stays low.
    for(var band=0;band<5;band++){
      final y=h*(.80+band*.046);
      final cell=w/(30-band*3);
      for(var i=0;i<30-band*3;i++){
        final x=i*cell;
        final center=x/w;
        if(center>.34-band*.015&&center<.65+band*.012)continue;
        final hh=h*(.012+random.nextDouble()*.024);
        final color=Color.lerp(ground,const Color(0xff426f57),random.nextDouble()*.37)!;
        canvas.drawRect(Rect.fromLTWH(x,y+random.nextDouble()*h*.014,cell+1,hh),Paint()..color=color);
      }
    }
    // Tiny distant voxel trees establish scale rather than walling off the view.
    for(var i=0;i<19;i++){
      final x=w*(.04+random.nextDouble()*.92);
      if(x>w*.44&&x<w*.68)continue;
      final y=h*(.755+random.nextDouble()*.08),t=h*(.014+random.nextDouble()*.015);
      canvas.drawRect(Rect.fromLTWH(x-t*.14,y-t*.3,t*.28,t*.7),Paint()..color=const Color(0xff6d7762));
      canvas.drawRect(Rect.fromLTWH(x-t*.6,y-t,t*1.2,t*.8),Paint()..color=const Color(0xff557e67));
      canvas.drawRect(Rect.fromLTWH(x-t*.4,y-t*1.25,t*.8,t*.35),Paint()..color=const Color(0xff70957a));
    }
    canvas.drawRect(rect,Paint()..color=Colors.white.withValues(alpha:.04));
  }
  @override
  bool shouldRepaint(covariant _LandscapePainter oldDelegate)=>oldDelegate.scenery!=scenery;
}
