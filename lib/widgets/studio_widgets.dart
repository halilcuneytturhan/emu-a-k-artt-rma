import 'package:flutter/material.dart';

import '../engine/brush.dart';

/// Atölyenin renkleri.
class Wood {
  static const dark = Color(0xFF2A1D14);
  static const mid = Color(0xFF4A3526);
  static const frame = Color(0xFF9A6634);
  static const cream = Color(0xFFF1E3CC);
  static const accent = Color(0xFFF0A85A);
}

/// Boya tüpü: kapak, metal gövde, renk bandı.
class PaintTube extends StatelessWidget {
  const PaintTube({super.key, required this.color, required this.name, required this.onTap});
  final Color color;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: name,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 34,
          height: 52,
          child: CustomPaint(painter: _TubePainter(color)),
        ),
      ),
    );
  }
}

class _TubePainter extends CustomPainter {
  _TubePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final cx = s.width / 2;
    // gölge
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(cx - 14, 12, 30, 36), const Radius.circular(5)),
      Paint()
        ..color = Colors.black38
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    // kapak
    final cap = RRect.fromRectAndRadius(Rect.fromLTWH(cx - 7, 0, 14, 10), const Radius.circular(3));
    canvas.drawRRect(cap, Paint()..color = const Color(0xFF2B2622));
    canvas.drawRect(Rect.fromLTWH(cx - 9, 8, 18, 4), Paint()..color = const Color(0xFF3A332D));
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
        ..shader = const LinearGradient(colors: [Color(0xFFCFCFCF), Colors.white, Color(0xFFB8B8B8)])
            .createShader(Rect.fromLTWH(cx - 15, 0, 30, 1)),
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
        Paint()..color = i.isEven ? const Color(0xFFB5B5B5) : const Color(0xFFE6E6E6),
      );
    }
  }

  @override
  bool shouldRepaint(_TubePainter old) => old.color != color;
}

/// Kendi çizdiğimiz alet simgeleri.
class ToolIcon extends StatelessWidget {
  const ToolIcon(this.tool, {super.key, required this.color});
  final Tool tool;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(30, 30), painter: _ToolPainter(tool, color));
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
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color.withValues(alpha: 0.3);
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
  bool shouldRepaint(_ToolPainter old) => old.tool != tool || old.color != color;
}

/// Fırçadaki rengi ve boya miktarını gösteren yuvarlak.
class BrushPreview extends StatelessWidget {
  const BrushPreview({super.key, required this.color, required this.load, required this.size});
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
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2))],
      ),
      alignment: Alignment.center,
      child: Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: load < 0.02 ? Colors.transparent : color.withValues(alpha: 0.35 + load * 0.65),
          border: load < 0.02 ? Border.all(color: Wood.cream.withValues(alpha: 0.5)) : null,
        ),
      ),
    );
  }
}
