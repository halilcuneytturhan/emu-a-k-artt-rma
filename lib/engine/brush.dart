import 'dart:math' as math;
import 'dart:typed_data';

import 'paint_surface.dart';

enum Tool { round, flat, knife, finger }

/// Fırçanın durumu: üstündeki renk, boya miktarı ve kıl dokusu.
class Brush {
  static const int bristleCount = 64;

  Tool tool = Tool.round;
  double size = 18; // ekran birimi (dp) cinsinden yarıçap
  double load = 0; // 0 = kuru, 1 = boyaya tam batırılmış
  double water = 0; // 0 = susuz, 1 = suya yeni batırılmış: boya incelir
  final Float32List color = Float32List(3); // absorbans
  final Float32List bristles = Float32List(bristleCount);
  final _rnd = math.Random();

  Brush() {
    newBristles();
  }

  /// Her vuruşta kılların dağılımı biraz değişir: daha doğal izler.
  void newBristles() {
    var prev = 0.7;
    for (var i = 0; i < bristleCount; i++) {
      final v = 0.3 + _rnd.nextDouble() * 0.7;
      prev = prev * 0.45 + v * 0.55;
      bristles[i] = prev;
    }
    bristles[0] *= 0.5;
    bristles[bristleCount - 1] *= 0.5;
  }

  void loadPaint(Float32List c) {
    color.setAll(0, c);
    load = 1;
  }

  /// Fırçayı suya batır: boya incelir; boyasız fırça suyla boyayı yayar.
  void dip() {
    water = 1;
  }

  /// Bezle silmek: fırça temiz ve kuru olur.
  void wipe() {
    load = 0;
    water = 0;
    color[0] = toAbsorbance(0.95);
    color[1] = toAbsorbance(0.94);
    color[2] = toAbsorbance(0.92);
  }
}

/// Bir parmak/kalem hareketini düzgün aralıklı izlere çevirir.
class Stroke {
  Stroke(this.surface, this.brush, double x, double y, this.r) {
    _lx = x;
    _ly = y;
    brush.newBristles();
    if (brush.tool == Tool.finger) {
      surface.sample(x, y, carry);
    }
  }

  final PaintSurface surface;
  final Brush brush;
  double r;
  late double _lx, _ly;
  double _dx = 1, _dy = 0, _rem = 0;
  bool _first = true;
  final Float32List carry = Float32List(3);

  Float32List get _col => brush.tool == Tool.finger ? carry : brush.color;

  void moveTo(double x, double y) {
    final mx = x - _lx, my = y - _ly;
    final dist = math.sqrt(mx * mx + my * my);
    if (dist < 0.5) return;
    final nx = mx / dist, ny = my / dist;
    // yönü yumuşat (fırça birden dönmez)
    _dx = _first ? nx : _dx * 0.6 + nx * 0.4;
    _dy = _first ? ny : _dy * 0.6 + ny * 0.4;
    final dl = math.sqrt(_dx * _dx + _dy * _dy);
    _dx /= dl;
    _dy /= dl;
    final step = math.max(1.0, r * 0.18);
    var t = step - _rem;
    while (t <= dist) {
      surface.dab(
        _lx + mx * t / dist,
        _ly + my * t / dist,
        _dx,
        _dy,
        brush,
        r,
        _col,
      );
      t += step;
    }
    _rem = dist - (t - step);
    _first = false;
    _lx = x;
    _ly = y;
    surface.commit();
  }

  /// Dokunup kaldırınca tek bir iz bırak.
  void tap() {
    surface.dab(_lx, _ly, _dx, _dy, brush, r, _col);
    surface.commit();
  }
}
