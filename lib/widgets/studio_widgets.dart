import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/brush.dart';

/// Atölyenin renkleri.
class Wood {
  static const dark = Color(0xFF22100A);
  static const mid = Color(0xFF4A2716);
  static const frame = Color(0xFF9A6634);
  static const cream = Color(0xFFF1E3CC);
  static const accent = Color(0xFFF3BC56);
}

/// Boya tüpü: kapak, metal gövde, renk bandı.
class PaintTube extends StatelessWidget {
  const PaintTube({
    super.key,
    required this.color,
    required this.name,
    required this.onTap,
    this.selected = false,
  });
  final Color color;
  final String name;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: name,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedSlide(
          offset: Offset(0, selected ? -0.08 : 0),
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutBack,
          child: SizedBox(
            width: 34,
            height: 52,
            child: CustomPaint(painter: _TubePainter(color, selected)),
          ),
        ),
      ),
    );
  }
}

class _TubePainter extends CustomPainter {
  _TubePainter(this.color, this.selected);
  final Color color;
  final bool selected;

  @override
  void paint(Canvas canvas, Size s) {
    final cx = s.width / 2;
    // gölge
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - 14, 12, 30, 36),
        const Radius.circular(5),
      ),
      Paint()
        ..color = Colors.black38
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    // kapak
    final cap = RRect.fromRectAndRadius(
      Rect.fromLTWH(cx - 7, 0, 14, 10),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      cap,
      Paint()..color = selected ? Wood.accent : const Color(0xFF2B2622),
    );
    canvas.drawRect(
      Rect.fromLTWH(cx - 9, 8, 18, 4),
      Paint()..color = const Color(0xFF3A332D),
    );
    // gövde
    final body = Path()
      ..moveTo(cx - 9, 12)
      ..lineTo(cx + 9, 12)
      ..lineTo(cx + 15, 22)
      ..lineTo(cx + 15, 42)
      ..lineTo(cx - 15, 42)
      ..lineTo(cx - 15, 22)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFCFCFCF), Colors.white, Color(0xFFB8B8B8)],
        ).createShader(Rect.fromLTWH(cx - 15, 0, 30, 1)),
    );
    // renk bandı
    canvas.drawRect(Rect.fromLTWH(cx - 15, 24, 30, 12), Paint()..color = color);
    canvas.drawRect(
      Rect.fromLTWH(cx - 15, 24, 30, 4),
      Paint()..color = Colors.white.withValues(alpha: 0.25),
    );
    // kıvrık uç
    for (var i = 0; i < 8; i++) {
      canvas.drawRect(
        Rect.fromLTWH(cx - 15 + i * 3.75, 42, 3.75, 7),
        Paint()
          ..color = i.isEven
              ? const Color(0xFFB5B5B5)
              : const Color(0xFFE6E6E6),
      );
    }
  }

  @override
  bool shouldRepaint(_TubePainter old) =>
      old.color != color || old.selected != selected;
}

/// Kendi çizdiğimiz alet simgeleri.
class ToolIcon extends StatelessWidget {
  const ToolIcon(this.tool, {super.key, required this.color, this.size = 30});
  final Tool tool;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size, size), painter: _ToolPainter(tool, color));
}

class _ToolPainter extends CustomPainter {
  _ToolPainter(this.tool, this.color);
  final Tool tool;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final k = s.width / 32;
    canvas.scale(k);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    Path head;
    switch (tool) {
      case Tool.round:
        canvas.drawLine(const Offset(27, 5), const Offset(15, 17), line);
        head = Path()
          ..moveTo(15, 17)
          ..cubicTo(11, 14, 7, 17, 7, 21)
          ..cubicTo(7, 24, 5, 26, 3, 28)
          ..cubicTo(9, 29, 16, 26, 17, 20)
          ..close();
      case Tool.flat:
        canvas.drawLine(const Offset(28, 4), const Offset(18, 14), line);
        head = Path()
          ..moveTo(14, 11)
          ..lineTo(21, 18)
          ..lineTo(15, 24)
          ..cubicTo(12, 27, 7, 28, 3, 29)
          ..cubicTo(4, 25, 5, 20, 8, 17)
          ..close();
      case Tool.knife:
        canvas.drawLine(const Offset(28, 4), const Offset(20, 12), line);
        head = Path()
          ..moveTo(20, 12)
          ..lineTo(6, 24)
          ..cubicTo(4, 26, 6, 29, 8, 27)
          ..lineTo(23, 15)
          ..close();
      case Tool.finger:
        head = Path()
          ..moveTo(12, 29)
          ..lineTo(12, 20)
          ..lineTo(9, 17)
          ..cubicTo(8, 15, 10, 13, 12, 15)
          ..lineTo(13, 16)
          ..lineTo(13, 6)
          ..cubicTo(13, 3, 17, 3, 17, 6)
          ..lineTo(17, 14)
          ..lineTo(23, 15)
          ..cubicTo(25, 15, 26, 17, 26, 19)
          ..lineTo(25, 29);
    }
    canvas.drawPath(head, fill);
    canvas.drawPath(head, line);
  }

  @override
  bool shouldRepaint(_ToolPainter old) =>
      old.tool != tool || old.color != color;
}

/// Fırçadaki rengi ve boya miktarını gösteren yuvarlak.
class BrushPreview extends StatelessWidget {
  const BrushPreview({
    super.key,
    required this.color,
    required this.load,
    required this.size,
  });
  final Color color;
  final double load;
  final double size;

  @override
  Widget build(BuildContext context) {
    final d = (size / 60 * 30).clamp(6.0, 30.0);
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Wood.mid,
        border: Border.all(color: Wood.cream, width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      alignment: Alignment.center,
      child: Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: load < 0.02
              ? Colors.transparent
              : color.withValues(alpha: 0.35 + load * 0.65),
          border: load < 0.02
              ? Border.all(color: Wood.cream.withValues(alpha: 0.5))
              : null,
        ),
      ),
    );
  }
}

/// Fırça silme bezi.
class RagWidget extends StatelessWidget {
  const RagWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 60,
      height: 50,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF2EADD), Color(0xFFD9CCB8)],
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(10),
          topRight: Radius.circular(18),
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(8),
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 6, offset: Offset(0, 3)),
        ],
      ),
      child: const Text(
        'Bez',
        style: TextStyle(color: Color(0xFF6B5442), fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Başparmak delikli, organik ressam paleti şekli.
class PaletteShape extends ShapeBorder {
  const PaletteShape();

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect r, {TextDirection? textDirection}) {
    final w = r.width, h = r.height;
    Offset p(double x, double y) => Offset(r.left + x * w, r.top + y * h);
    final outer = Path()
      ..moveTo(p(0.5, 0).dx, p(0.5, 0).dy)
      ..cubicTo(
        p(0.85, 0).dx,
        p(0.85, 0).dy,
        p(1, 0.22).dx,
        p(1, 0.22).dy,
        p(1, 0.5).dx,
        p(1, 0.5).dy,
      )
      ..cubicTo(
        p(1, 0.85).dx,
        p(1, 0.85).dy,
        p(0.78, 1).dx,
        p(0.78, 1).dy,
        p(0.5, 1).dx,
        p(0.5, 1).dy,
      )
      ..cubicTo(
        p(0.3, 1).dx,
        p(0.3, 1).dy,
        p(0.22, 0.86).dx,
        p(0.22, 0.86).dy,
        p(0.12, 0.88).dx,
        p(0.12, 0.88).dy,
      )
      ..cubicTo(
        p(0.02, 0.9).dx,
        p(0.02, 0.9).dy,
        p(0, 0.7).dx,
        p(0, 0.7).dy,
        p(0, 0.5).dx,
        p(0, 0.5).dy,
      )
      ..cubicTo(
        p(0, 0.2).dx,
        p(0, 0.2).dy,
        p(0.2, 0).dx,
        p(0.2, 0).dy,
        p(0.5, 0).dx,
        p(0.5, 0).dy,
      )
      ..close();
    final hole = Path()
      ..addOval(
        Rect.fromCenter(
          center: p(0.16, 0.66),
          width: w * 0.09,
          height: h * 0.16,
        ),
      );
    return Path.combine(PathOperation.difference, outer, hole);
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}

/// Paletin kenarına kalınlık veren ışık ve gölge.
class PaletteBevelPainter extends CustomPainter {
  const PaletteBevelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = const PaletteShape().getOuterPath(Offset.zero & size);
    final rect = Offset.zero & size;
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x66FFF3DC), Color(0x00000000), Color(0x80140B04)],
          stops: [0, 0.5, 1],
        ).createShader(rect),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x55140B04),
    );
  }

  @override
  bool shouldRepaint(PaletteBevelPainter oldDelegate) => false;
}

/// Su kavanozu: dokununca fırça suya batar, su dalgalanır.
/// [tint] batırılan boyalarla yavaş yavaş bulanan suyun rengi.
class WaterJar extends StatefulWidget {
  const WaterJar({super.key, required this.tint, required this.dips, required this.onDip});
  final Color tint;
  final int dips; // her batırmada artar: dalga animasyonunu tetikler
  final VoidCallback onDip;

  @override
  State<WaterJar> createState() => _WaterJarState();
}

class _WaterJarState extends State<WaterJar> with SingleTickerProviderStateMixin {
  late final AnimationController _wave =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didUpdateWidget(WaterJar old) {
    super.didUpdateWidget(old);
    if (old.dips != widget.dips) _wave.forward(from: 0);
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Su kavanozu: fırçayı suya batır',
      child: Tooltip(
        message: 'Suya batır',
        child: GestureDetector(
          onTap: widget.onDip,
          child: AnimatedBuilder(
            animation: _wave,
            builder: (_, _) => CustomPaint(
              size: const Size(58, 64),
              painter: _JarPainter(widget.tint, _wave.isAnimating ? _wave.value : 1),
            ),
          ),
        ),
      ),
    );
  }
}

class _JarPainter extends CustomPainter {
  _JarPainter(this.tint, this.t);
  final Color tint;
  final double t; // 0..1 dalga ilerlemesi

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(4, 10, w - 8, h - 12),
      topLeft: const Radius.circular(8),
      topRight: const Radius.circular(8),
      bottomLeft: const Radius.circular(14),
      bottomRight: const Radius.circular(14),
    );
    // gölge
    canvas.drawRRect(
      body.shift(const Offset(0, 3)),
      Paint()
        ..color = Colors.black45
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    // cam gövde
    canvas.drawRRect(body, Paint()..color = Colors.white.withValues(alpha: 0.10));

    // su: dalgalı üst yüzey
    final amp = (1 - t) * 3.2;
    final level = 26.0;
    final water = Path()..moveTo(4, level);
    for (var x = 4.0; x <= w - 4; x += 2) {
      water.lineTo(x, level + math.sin(x * 0.35 + t * 14) * amp);
    }
    water
      ..lineTo(w - 4, h - 2)
      ..lineTo(4, h - 2)
      ..close();
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawPath(
      water,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tint.withValues(alpha: 0.55), tint.withValues(alpha: 0.85)],
        ).createShader(Rect.fromLTWH(0, level, w, h - level)),
    );
    // su yüzeyindeki parlak çizgi
    canvas.drawLine(Offset(8, level + 1), Offset(w - 8, level + 1),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.45)
          ..strokeWidth = 1.2);
    canvas.restore();

    // camın kenarı ve parlaması
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.55),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(9, 16, 5, h - 30), const Radius.circular(3)),
      Paint()..color = Colors.white.withValues(alpha: 0.45),
    );
    // ağız kısmı
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(1, 5, w - 2, 9), const Radius.circular(4)),
      Paint()..color = Colors.white.withValues(alpha: 0.22),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(1, 5, w - 2, 9), const Radius.circular(4)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.6),
    );
  }

  @override
  bool shouldRepaint(_JarPainter old) => old.tint != tint || old.t != t;
}
