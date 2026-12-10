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

/// Paletin üstünde duran su kabı (yukarıdan görünüm). Dokununca fırça
/// suya batar ve su halka halka dalgalanır. [tint] batırılan boyalarla
/// yavaş yavaş bulanan suyun rengi.
class WaterCup extends StatefulWidget {
  const WaterCup({
    super.key,
    required this.tint,
    required this.dips,
    required this.onDip,
  });
  final Color tint;
  final int dips; // her batırmada artar: dalga animasyonunu tetikler
  final VoidCallback onDip;

  @override
  State<WaterCup> createState() => _WaterCupState();
}

class _WaterCupState extends State<WaterCup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didUpdateWidget(WaterCup old) {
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
      label: 'Su kabı: fırçayı suya batır',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onDip,
        child: AnimatedBuilder(
          animation: _wave,
          builder: (_, _) => CustomPaint(
            painter: _CupPainter(
              widget.tint,
              _wave.isAnimating ? _wave.value : -1,
            ),
          ),
        ),
      ),
    );
  }
}

class _CupPainter extends CustomPainter {
  _CupPainter(this.tint, this.t);
  final Color tint;
  final double t; // dalga ilerlemesi 0..1, -1 = durgun

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = math.min(s.width, s.height) / 2;
    // palete düşen gölge
    canvas.drawCircle(
      c + Offset(r * 0.06, r * 0.12),
      r * 0.98,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.12),
    );
    // pişmiş toprak kabın dış kenarı
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE29A6C), Color(0xFFB4593A), Color(0xFF7E3622)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    // sırlı iç kısım
    final inner = r * 0.82;
    canvas.drawCircle(
      c,
      inner,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6E2C19), Color(0xFFF4E9DC)],
          stops: [0.0, 0.35],
        ).createShader(Rect.fromCircle(center: c, radius: inner)),
    );
    // su
    final wr = inner * 0.9;
    final rect = Rect.fromCircle(center: c, radius: wr);
    canvas.drawCircle(
      c,
      wr,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.35),
          colors: [
            Color.lerp(tint, Colors.white, 0.35)!,
            tint,
            Color.lerp(tint, Colors.black, 0.25)!,
          ],
          stops: const [0, 0.6, 1],
        ).createShader(rect),
    );
    // dalga halkaları
    if (t >= 0) {
      for (var k = 0; k < 3; k++) {
        final p = t - k * 0.18;
        if (p <= 0 || p >= 1) continue;
        canvas.drawCircle(
          c,
          wr * p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.04 * (1 - p) + 0.6
            ..color = Colors.white.withValues(alpha: 0.55 * (1 - p)),
        );
      }
    }
    // kenarın iç gölgesi ve yansıma
    canvas.drawCircle(
      c,
      wr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.06
        ..color = Colors.black.withValues(alpha: 0.12),
    );
    canvas.drawCircle(
      c + Offset(-wr * 0.42, -wr * 0.42),
      wr * 0.12,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: wr * 0.78),
      math.pi * 1.05,
      math.pi * 0.35,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * 0.05
        ..color = Colors.white.withValues(alpha: 0.35),
    );
    // kenarın üst parlaması
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.91),
      math.pi * 1.0,
      math.pi * 0.5,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * 0.06
        ..color = Colors.white.withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(_CupPainter old) => old.tint != tint || old.t != t;
}

/// Paleti temizleyen sünger.
class Sponge extends StatelessWidget {
  const Sponge({super.key, this.size = const Size(54, 40)});
  final Size size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: size, painter: _SpongePainter());
}

class _SpongePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 4, s.width - 4, s.height - 8),
      const Radius.circular(9),
    );
    canvas.drawRRect(
      r.shift(const Offset(0, 3)),
      Paint()
        ..color = Colors.black45
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    // yan yüz (kalınlık)
    canvas.drawRRect(
      r.shift(const Offset(0, 3)),
      Paint()..color = const Color(0xFFB98A2E),
    );
    // üst yüz
    canvas.drawRRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF7D774), Color(0xFFE4B548)],
        ).createShader(r.outerRect),
    );
    // gözenekler
    final rnd = math.Random(5);
    final pore = Paint()
      ..color = const Color(0xFFB8862A).withValues(alpha: 0.55);
    for (var i = 0; i < 26; i++) {
      final p = Offset(
        r.left + 6 + rnd.nextDouble() * (r.width - 12),
        r.top + 5 + rnd.nextDouble() * (r.height - 10),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: p,
          width: 1.6 + rnd.nextDouble() * 2.6,
          height: 1.4 + rnd.nextDouble() * 2,
        ),
        pore,
      );
    }
    // üstteki boya lekesi: temizlik izi
    canvas.drawOval(
      Rect.fromLTWH(r.right - 18, r.top + 4, 12, 7),
      Paint()..color = const Color(0xFF1E3F9E).withValues(alpha: 0.35),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(_SpongePainter old) => false;
}
