// Uygulama simgesini üretir:  flutter test tool/make_icon_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:emupaint/widgets/studio_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('simge', () async {
    for (final fg in [false, true]) {
      const s = 1024.0;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      if (!fg) {
        c.drawRect(
          const Rect.fromLTWH(0, 0, s, s),
          Paint()
            ..shader = const RadialGradient(
              colors: [Color(0xFF5B4130), Color(0xFF2A1D14)],
            ).createShader(const Rect.fromLTWH(0, 0, s, s)),
        );
      }
      // adaptive simgede içerik ortadaki %66 alanda kalmalı
      final k = fg ? 0.62 : 0.80;
      c.translate(s * (1 - k) / 2, s * (1 - k) / 2 + s * 0.03);
      c.scale(k);
      final pal = const PaletteShape().getOuterPath(
        const Rect.fromLTWH(40, 150, 944, 760),
      );
      c.drawPath(
        pal.shift(const Offset(0, 24)),
        Paint()
          ..color = Colors.black45
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
      );
      c.drawPath(
        pal,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE2C496), Color(0xFFC79A62)],
          ).createShader(const Rect.fromLTWH(0, 0, s, s)),
      );
      const blobs = [
        Color(0xFFF5D21F),
        Color(0xFFD7261E),
        Color(0xFF1E3F9E),
        Color(0xFF1A8FC9),
        Color(0xFFF7F5EE),
      ];
      for (var i = 0; i < blobs.length; i++) {
        final a = math.pi * (1.12 + 0.76 * i / (blobs.length - 1));
        final o = Offset(512 + math.cos(a) * 340, 560 + math.sin(a) * 280);
        c.drawCircle(
          o + const Offset(6, 10),
          62,
          Paint()..color = Colors.black26,
        );
        c.drawCircle(o, 62, Paint()..color = blobs[i]);
        c.drawCircle(
          o + const Offset(-20, -22),
          18,
          Paint()..color = Colors.white54,
        );
      }
      // fırça
      c.save();
      c.translate(600, 720);
      c.rotate(-0.75);
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-24, -420, 48, 380),
          const Radius.circular(24),
        ),
        Paint()..color = const Color(0xFFF0A85A),
      );
      c.drawRect(
        const Rect.fromLTWH(-30, -60, 60, 70),
        Paint()..color = const Color(0xFFCFCFCF),
      );
      final tip = Path()
        ..moveTo(-30, 10)
        ..quadraticBezierTo(-36, 90, 0, 150)
        ..quadraticBezierTo(36, 90, 30, 10)
        ..close();
      c.drawPath(tip, Paint()..color = const Color(0xFF1E3F9E));
      c.restore();
      final img = await rec.endRecording().toImage(1024, 1024);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(fg ? 'assets/icon/foreground.png' : 'assets/icon/icon.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    }
  });
}
