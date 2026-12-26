import 'package:flutter/material.dart';

/// Local artwork for the installer. No network requests or external launcher assets.
class ComponentIcon extends StatelessWidget {
  final String name;
  final double size;
  const ComponentIcon(this.name, {super.key, this.size = 42});

  @override
  Widget build(BuildContext context) {
    final symbol = switch (name) {
      'Fabric API' => (Icons.hub_rounded,0xff795330,0xffffefd7),
      'Quilt API' => (Icons.hub_rounded,0xff795598,0xffefe3fc),
      'Architectury API' => (Icons.architecture_rounded,0xff326297,0xffdcecff),
      'Cloth Config' => (Icons.settings_suggest_rounded,0xffbd5c27,0xffffead8),
      '不添加光影' => (Icons.light_mode_outlined,0xff536e79,0xffe5eff2),
      'liteloader' => (Icons.flight_outlined,0xffa77c2f,0xffffefd3),
      'ornithe' => (Icons.flutter_dash,0xff295965,0xffd9efee),
      'legacyfabric' => (Icons.layers_outlined,0xff775735,0xffffebd3),
      'OptiFine' || 'optifine' => (Icons.hd_outlined,0xffa83734,0xffffe5e4),
      'Iris' => (Icons.filter_vintage_rounded,0xff6956b8,0xffe9e4ff),
      'NeOculus' => (Icons.visibility_rounded,0xff624299,0xffefe6ff),
      'Oculus' => (Icons.visibility_rounded,0xff286db0,0xffddecff),
      'Sodium' => (Icons.speed_rounded,0xff247740,0xffdef5d6),
      _ => null,
    };
    if (symbol != null) {
      return Container(width:size,height:size,
        decoration:BoxDecoration(color:Color(symbol.$3),borderRadius:BorderRadius.circular(11)),
        child:Icon(symbol.$1,color:Color(symbol.$2),size:size*.68));
    }
    return ClipRRect(borderRadius:BorderRadius.circular(10),
      child: CustomPaint(size:Size.square(size),painter:_TileArt(name)));
  }
}

class _TileArt extends CustomPainter {
  final String name;
  const _TileArt(this.name);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width/16);
    final paint = Paint()..isAntiAlias=false;
    void rect(int x,int y,int w,int h,int color) => canvas.drawRect(
      Rect.fromLTWH(x.toDouble(),y.toDouble(),w.toDouble(),h.toDouble()),
      paint..color=Color(0xff000000 | color));
    void bg(int color) => rect(0,0,16,16,color);
    switch(name) {
      case 'fabric':
        bg(0xffefd4);
        canvas.translate(8,8);
        canvas.rotate(.53);
        canvas.translate(-8,-8);
        rect(4,1,8,14,0x674731);
        rect(3,2,10,2,0x674731);
        rect(3,12,10,2,0x674731);
        rect(5,2,6,12,0xce9f63);
        rect(5,4,6,8,0xfff5cd);
        rect(9,4,2,8,0xdfba86);
        for (int y in [5,8,10]) { rect(5,y,5,1,0xb18b5f); }
        rect(6,4,1,8,0xfff9e0);
        break;
      case 'quilt':
        bg(0x523e70);
        const patches=[0xff968f,0xe6d6ff,0x61ceca,0x77d6b9,0xf2ba70,0xca9fe4,0xac90ee,0xef89bb,0xffdc8b];
        for (int i=0;i<9;i++) {
          final x=2+4*(i%3), y=2+4*(i~/3);
          rect(x,y,4,4,patches[i]);
          rect(x,y,2,1,0xfff3dc);
          rect(x,y+2,1,1,0x654a7b);
        }
        break;
      case 'forge':
        bg(0xdce8f2);
        rect(1,4,14,2,0x28394b);
        rect(2,6,12,1,0x28394b);
        rect(3,7,9,1,0x28394b);
        rect(5,8,6,3,0x28394b);
        rect(4,11,8,1,0x28394b);
        rect(3,12,10,2,0x28394b);
        rect(1,3,14,1,0x647e94);
        rect(3,4,10,1,0xb9cfde);
        rect(6,8,2,3,0x526d84);
        rect(4,12,8,1,0x667f94);
        break;
      case 'neoforge':
        bg(0xffe7d1);
        for (final x in [2,11]) {
          rect(x,2,3,6,0xaf4727);
          rect(x+1,3,1,3,0x70363b);
        }
        rect(2,6,12,6,0xf7812a);
        rect(4,5,8,7,0xf7812a);
        rect(4,11,8,2,0xfffcdf);
        rect(6,13,4,1,0xfffcdf);
        rect(2,10,4,2,0xfffcdf);
        rect(10,10,4,2,0xfffcdf);
        for (final x in [4,10]) { rect(x,8,2,2,0x492c29); }
        rect(7,11,2,2,0x492c29);
        break;
      default:
        final dusk = name == 'Complementary Reimagined';
        final dawn = name == 'BSL';
        bg(dusk ? 0x7263b4 : dawn ? 0xffac63 : 0x91d9e2);
        rect(0,6,16,6,dusk ? 0xf095b1 : dawn ? 0xffcd72 : 0xc4eddd);
        rect(9,3,4,4,0xfff4bd);
        rect(10,2,2,6,0xfff4bd);
        rect(8,4,6,2,0xfff4bd);
        for(int x=0;x<16;x++) {
          final h = 5 + (x-4).abs();
          rect(x,h,1,16-h,dusk ? 0x554288 : dawn ? 0xbf663c : 0x47966b);
          final front=8+(x-13).abs()~/2;
          rect(x,front,1,16-front,dusk ? 0x363067 : dawn ? 0x713c46 : 0x215d4d);
        }
        rect(0,13,16,3,dusk ? 0x9885ea : dawn ? 0xeb8861 : 0x5fa9ba);
        rect(8,13,5,1,0xffe9ad);
        rect(10,15,2,1,0xffe9ad);
    }
  }

  @override bool shouldRepaint(_TileArt oldDelegate) => name != oldDelegate.name;
}
