import 'package:emupaint/engine/brush.dart';
import 'package:emupaint/engine/paint_surface.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:math' as math;
import 'dart:typed_data';

void main() {
  test('mavi + sarı palette yeşile karışır', () {
    final s = PaintSurface(100, 100, kind: SurfaceKind.wood);
    final blue = Float32List.fromList([
      toAbsorbance(0.12),
      toAbsorbance(0.25),
      toAbsorbance(0.62),
    ]);
    final yellow = Float32List.fromList([
      toAbsorbance(0.96),
      toAbsorbance(0.82),
      toAbsorbance(0.12),
    ]);
    s.blob(50, 50, 20, blue);
    final b = Brush()..loadPaint(yellow);
    for (var k = 0; k < 6; k++) {
      final st = Stroke(s, b, 30, 50, 15);
      st.moveTo(70, 50);
      st.moveTo(30, 52);
    }
    final out = Float32List(3);
    s.sample(50, 50, out);
    final rgb = out.map((v) => math.exp(-v)).toList();
    expect(rgb[1] > rgb[0] && rgb[1] > rgb[2], isTrue, reason: '$rgb');
  });

  test('kaydet / yükle aynı resmi verir', () {
    final s = PaintSurface(64, 48, kind: SurfaceKind.linen);
    final b = Brush()..loadPaint(Float32List.fromList([0.2, 1.5, 2.5]));
    Stroke(s, b, 5, 5, 8).moveTo(60, 40);
    final bytes = PaintSurface.encode(s.snapshot());
    final (a, h) = PaintSurface.decode(bytes, 64, 48)!;
    for (var i = 0; i < a.length; i++) {
      expect((a[i] - s.a[i]).abs() < 0.001, isTrue);
    }
    for (var i = 0; i < h.length; i++) {
      expect((h[i] - s.height[i]).abs() < 0.001, isTrue);
    }
    expect(PaintSurface.decode(bytes, 32, 32), isNull);
  });

  test('geri al / ileri al', () {
    final s = PaintSurface(40, 40, kind: SurfaceKind.linen);
    final b = Brush()..loadPaint(Float32List.fromList([3, 3, 3]));
    final before = Float32List.fromList(s.a);
    s.pushUndo();
    Stroke(s, b, 5, 20, 6).moveTo(35, 20);
    final after = Float32List.fromList(s.a);
    bool near(Float32List x, Float32List y) {
      for (var i = 0; i < x.length; i++) {
        if ((x[i] - y[i]).abs() > 0.001) return false;
      }
      return true;
    }

    s.undo();
    expect(near(s.a, before), isTrue);
    s.redo();
    expect(near(s.a, after), isTrue);
    expect(s.canRedo, isFalse);
  });

  test('su boyayı inceltir', () {
    double thickness(bool wet) {
      final s = PaintSurface(200, 60, kind: SurfaceKind.linen);
      final b = Brush()..loadPaint(Float32List.fromList([0.3, 1.2, 2.0]));
      if (wet) b.dip();
      Stroke(s, b, 10, 30, 10).moveTo(190, 30);
      var sum = 0.0;
      for (final v in s.height) {
        sum += v;
      }
      return sum;
    }

    expect(thickness(true) < thickness(false) * 0.6, isTrue);
  });

  test('çok karolu, çok adımlı geri al', () {
    final s = PaintSurface(300, 260, kind: SurfaceKind.linen);
    final b = Brush()..loadPaint(Float32List.fromList([3, 0.2, 0.2]));
    bool near(Float32List x, Float32List y) {
      for (var i = 0; i < x.length; i++) {
        if ((x[i] - y[i]).abs() > 0.001) return false;
      }
      return true;
    }

    final states = [Float32List.fromList(s.a)];
    for (final y in [40.0, 130.0, 220.0]) {
      s.pushUndo();
      Stroke(s, b, 10, y, 14).moveTo(290, y + 20); // karoları aşar
      states.add(Float32List.fromList(s.a));
    }
    s.pushUndo();
    s.clear();
    for (var i = states.length - 1; i >= 0; i--) {
      s.undo();
      expect(near(s.a, states[i]), isTrue, reason: 'adım $i');
    }
    expect(s.canUndo, isFalse);
    s.redo();
    s.redo();
    expect(near(s.a, states[2]), isTrue);
  });
}
