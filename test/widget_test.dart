import 'package:emupaint/engine/brush.dart';
import 'package:emupaint/engine/paint_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:math' as math;
import 'dart:typed_data';

void main() {
  test('mavi + sarı palette yeşile karışır', () {
    final s = PaintSurface(100, 100, kind: SurfaceKind.wood);
    final blue = Float32List.fromList([toAbsorbance(0.12), toAbsorbance(0.25), toAbsorbance(0.62)]);
    final yellow = Float32List.fromList([toAbsorbance(0.96), toAbsorbance(0.82), toAbsorbance(0.12)]);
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
}
