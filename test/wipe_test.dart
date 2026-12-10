import 'dart:typed_data';

import 'package:emupaint/engine/brush.dart';
import 'package:emupaint/engine/paint_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Float32List red() {
  const c = Color(0xFFD02020);
  return Float32List.fromList([
    toAbsorbance(c.r),
    toAbsorbance(c.g),
    toAbsorbance(c.b),
  ]);
}

void main() {
  test('bezle silinen fırça ıslak boyadan geçince yeniden boyamaz', () {
    final s = PaintSurface(400, 200, kind: SurfaceKind.linen);
    final b = Brush()..loadPaint(red());
    // sol yarıya kalın kırmızı boya
    for (var y = 20.0; y < 180; y += 10) {
      final st = Stroke(s, b, 10, y, 14);
      for (var x = 10.0; x <= 180; x += 4) {
        st.moveTo(x, y);
      }
      b.loadPaint(red());
    }
    final before = Float32List.fromList(s.a);

    b.wipe();
    expect(b.load, 0);
    // kuru fırçayla kırmızının içinden boş tarafa doğru uzun vuruşlar
    for (var y = 40.0; y < 160; y += 20) {
      final st = Stroke(s, b, 60, y, 14);
      for (var x = 60.0; x <= 390; x += 3) {
        st.moveTo(x, y);
      }
    }
    expect(b.load, lessThan(0.03), reason: 'silinmiş fırça dolmamalı');

    // boş taraf (x > 260) kırmızılaşmamalı
    var changed = 0.0;
    for (var y = 30; y < 170; y++) {
      for (var x = 260; x < 400; x++) {
        final i3 = (y * 400 + x) * 3;
        changed += (s.a[i3 + 1] - before[i3 + 1]).abs();
      }
    }
    expect(changed, lessThan(1.0));
  });

  test('boyalı fırça yine tuvalden boya toplayıp karıştırır', () {
    final s = PaintSurface(200, 100, kind: SurfaceKind.linen);
    final b = Brush()..loadPaint(red());
    final st = Stroke(s, b, 10, 50, 12);
    for (var x = 10.0; x <= 190; x += 3) {
      st.moveTo(x, 50);
    }
    expect(b.load, greaterThan(0.03));
  });
}
