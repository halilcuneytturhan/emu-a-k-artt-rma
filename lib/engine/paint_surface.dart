import 'dart:async';
import 'dart:math' as math;
import 'dart:io' show gzip;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'dart:typed_data';

import 'brush.dart';

/// Renkleri "emilim" (absorbans = -ln(yansıma)) uzayında tutar.
/// Bu uzayda doğrusal karışım, gerçek pigmentlere benzer şekilde
/// çıkarımlı karışım verir: mavi + sarı = yeşil.
double toAbsorbance(double c) => -math.log(math.max(c, 0.003));

class _ExpLut {
  static const int size = 2048;
  static const double maxA = 8.0;
  static final Float32List table = () {
    final t = Float32List(size + 1);
    for (var i = 0; i <= size; i++) {
      t[i] = math.exp(-i / size * maxA) * 255.0;
    }
    return t;
  }();
  static double get(double a) {
    if (a <= 0) return 255.0;
    final i = (a * (size / maxA)).toInt();
    return i >= size ? table[size] : table[i];
  }
}

enum SurfaceKind { linen, wood }

/// Islak boyanın tutulduğu yüzey: tuval ya da palet.
class PaintSurface extends ChangeNotifier {
  PaintSurface(this.w, this.h, {required this.kind}) {
    final n = w * h;
    a = Float32List(n * 3);
    a0 = Float32List(n * 3);
    height = Float32List(n);
    tex = Float32List(n);
    rgba = Uint8List(n * 4);
    _initBase();
    _markAll();
    commit();
  }

  final int w, h;
  final SurfaceKind kind;
  late Float32List a; // boya rengi (absorbans, 3 kanal)
  late Float32List a0; // boş yüzeyin rengi
  late Float32List height; // boya kalınlığı (kabartma)
  late Float32List tex; // keten / ahşap dokusu
  late Uint8List rgba;
  ui.Image? image;

  int _dx0 = 1 << 30, _dy0 = 1 << 30, _dx1 = -1, _dy1 = -1;
  bool _decoding = false, _pending = false;
  final List<(Float32List, Float32List)> _undo = [];
  final List<(Float32List, Float32List)> _redo = [];

  /// Son kayıttan beri değişiklik var mı?
  bool dirty = false;

  void _initBase() {
    final rnd = math.Random(7);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        double r, g, b;
        if (kind == SurfaceKind.linen) {
          final weave = math.sin(x * 1.9) * math.sin(y * 1.9);
          tex[i] = weave * 0.05 + rnd.nextDouble() * 0.035;
          final v = rnd.nextDouble() * 0.015;
          r = 0.95 - v;
          g = 0.93 - v;
          b = 0.88 - v;
        } else {
          final grain = math.sin(y * 0.09 + math.sin(x * 0.013) * 3.0) * 0.5 + 0.5;
          final fine = math.sin(y * 0.8 + x * 0.02) * 0.5 + 0.5;
          tex[i] = grain * 0.05 + fine * 0.02;
          final d = grain * 0.07 + fine * 0.03 + rnd.nextDouble() * 0.01;
          r = 0.86 - d;
          g = 0.72 - d * 1.1;
          b = 0.53 - d * 1.2;
        }
        a0[i * 3] = toAbsorbance(r);
        a0[i * 3 + 1] = toAbsorbance(g);
        a0[i * 3 + 2] = toAbsorbance(b);
      }
    }
    a.setAll(0, a0);
  }

  void _markAll() {
    _dx0 = 0;
    _dy0 = 0;
    _dx1 = w - 1;
    _dy1 = h - 1;
  }

  void _mark(int x0, int y0, int x1, int y1) {
    if (x0 < _dx0) _dx0 = x0;
    if (y0 < _dy0) _dy0 = y0;
    if (x1 > _dx1) _dx1 = x1;
    if (y1 > _dy1) _dy1 = y1;
  }

  // ---------------------------------------------------------------- geçmiş

  void pushUndo() {
    _undo.add((Float32List.fromList(a), Float32List.fromList(height)));
    if (_undo.length > 12) _undo.removeAt(0);
    _redo.clear();
    dirty = true;
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add((a, height));
    final (sa, sh) = _undo.removeLast();
    _apply(sa, sh);
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add((a, height));
    final (sa, sh) = _redo.removeLast();
    _apply(sa, sh);
  }

  /// Yarım kalan vuruşu iptal et (ör. iki parmakla yakınlaştırmaya geçince).
  void revertLast() {
    if (_undo.isEmpty) return;
    final (sa, sh) = _undo.removeLast();
    _apply(sa, sh);
  }

  void _apply(Float32List sa, Float32List sh) {
    a = sa;
    height = sh;
    dirty = true;
    _markAll();
    commit();
  }

  // ---------------------------------------------------------------- kayıt

  /// Islak boya durumunu sıkıştırılmış bayt dizisine çevirir.
  /// Ağır iş olduğu için [compute] ile ayrı iş parçacığında çalıştırılabilir.
  static Uint8List encode((int, int, Float32List, Float32List) s) {
    final (w, h, a, height) = s;
    final n = w * h;
    final q = Uint16List(n * 4 + 4);
    q[0] = 0x454D; // 'EM'
    q[1] = 1; // sürüm
    q[2] = w;
    q[3] = h;
    for (var i = 0; i < n * 3; i++) {
      q[4 + i] = (a[i] * 8000).clamp(0, 65535).toInt();
    }
    for (var i = 0; i < n; i++) {
      q[4 + n * 3 + i] = (height[i] * 16000).clamp(0, 65535).toInt();
    }
    return Uint8List.fromList(gzip.encode(q.buffer.asUint8List()));
  }

  static (Float32List, Float32List)? decode(Uint8List bytes, int w, int h) {
    final raw = Uint8List.fromList(gzip.decode(bytes));
    final q = raw.buffer.asUint16List();
    if (q.length < 4 || q[0] != 0x454D || q[2] != w || q[3] != h) return null;
    final n = w * h;
    final a = Float32List(n * 3), height = Float32List(n);
    for (var i = 0; i < n * 3; i++) {
      a[i] = q[4 + i] / 8000;
    }
    for (var i = 0; i < n; i++) {
      height[i] = q[4 + n * 3 + i] / 16000;
    }
    return (a, height);
  }

  (int, int, Float32List, Float32List) snapshot() =>
      (w, h, Float32List.fromList(a), Float32List.fromList(height));

  void restore(Float32List sa, Float32List sh) {
    a = sa;
    height = sh;
    _undo.clear();
    _redo.clear();
    dirty = false;
    _markAll();
    commit();
  }

  void clear() {
    pushUndo();
    a.setAll(0, a0);
    height.fillRange(0, height.length, 0);
    dirty = true;
    _markAll();
    commit();
  }

  // ---------------------------------------------------------------- örnekleme

  /// (x,y) çevresindeki ortalama boya rengini [out]'a yazar.
  void sample(double x, double y, Float32List out) {
    final cx = x.round().clamp(0, w - 1), cy = y.round().clamp(0, h - 1);
    double s0 = 0, s1 = 0, s2 = 0;
    var n = 0;
    for (var yy = math.max(0, cy - 2); yy <= math.min(h - 1, cy + 2); yy++) {
      for (var xx = math.max(0, cx - 2); xx <= math.min(w - 1, cx + 2); xx++) {
        final i3 = (yy * w + xx) * 3;
        s0 += a[i3];
        s1 += a[i3 + 1];
        s2 += a[i3 + 2];
        n++;
      }
    }
    out[0] = s0 / n;
    out[1] = s1 / n;
    out[2] = s2 / n;
  }

  // ---------------------------------------------------------------- fırça izi

  /// Tek bir fırça izi. (dx,dy): hareket yönü (birim vektör).
  /// [col]: fırçadaki renk (güncellenir), parmak için ayrı taşıyıcı renk.
  void dab(double x, double y, double dx, double dy, Brush brush, double r,
      Float32List col) {
    final tool = brush.tool;
    final isFinger = tool == Tool.finger;
    final load = isFinger ? 0.0 : brush.load;
    final bristles = brush.bristles;
    final ext = r.ceil() + 1;
    final x0 = math.max(0, (x - ext).floor()), x1 = math.min(w - 1, (x + ext).ceil());
    final y0 = math.max(0, (y - ext).floor()), y1 = math.min(h - 1, (y + ext).ceil());
    if (x0 > x1 || y0 > y1) return;

    final c0 = col[0], c1 = col[1], c2 = col[2];
    final rf = isFinger ? r * 0.7 : r;
    final invR2 = 1.0 / (rf * rf);
    final invR = 1.0 / r;
    final flatLen = r * 0.35, knifeLen = r * 0.18;
    final knifeLevel = 0.9 + load * 1.4;

    double pw = 0, p0 = 0, p1 = 0, p2 = 0, depSum = 0;

    for (var py = y0; py <= y1; py++) {
      final ddy = py - y;
      for (var px = x0; px <= x1; px++) {
        final ddx = px - x;
        final along = ddx * dx + ddy * dy;
        final perp = -ddx * dy + ddy * dx;
        double f;
        switch (tool) {
          case Tool.round:
          case Tool.finger:
            final d2 = (ddx * ddx + ddy * ddy) * invR2;
            if (d2 > 1) continue;
            f = 1 - d2 * d2;
          case Tool.flat:
            final u = perp * invR, v = along / flatLen;
            if (u > 1 || u < -1 || v > 1 || v < -1) continue;
            final u2 = u * u, u4 = u2 * u2;
            f = (1 - u4 * u4) * (1 - v * v);
          case Tool.knife:
            final u = perp * invR, v = along / knifeLen;
            if (u > 1 || u < -1 || v > 1 || v < -1) continue;
            final u2 = u * u, u4 = u2 * u2, v2 = v * v;
            f = (1 - u4 * u4) * (1 - v2 * v2);
        }
        var bi = ((perp * invR + 1) * 0.5 * (Brush.bristleCount - 1)).toInt();
        if (bi < 0) bi = 0;
        if (bi >= Brush.bristleCount) bi = Brush.bristleCount - 1;
        final s = tool == Tool.knife ? f : f * bristles[bi];
        if (s <= 0.001) continue;

        final i = py * w + px, i3 = i * 3;
        final hh = height[i];
        final wet = hh > 1 ? 1.0 : hh;
        final sw = s * wet;
        pw += sw;
        p0 += a[i3] * sw;
        p1 += a[i3 + 1] * sw;
        p2 += a[i3 + 2] * sw;

        double mixT;
        double nh;
        switch (tool) {
          case Tool.round:
          case Tool.flat:
            final dep = s * load * 0.55;
            depSum += dep;
            mixT = dep;
            nh = hh * (1 - s * 0.12) + dep * 1.4;
          case Tool.knife:
            if (load > 0.05) {
              final dep = s * load * 0.8;
              depSum += dep;
              mixT = dep;
              nh = hh + (knifeLevel - hh) * s * 0.6;
            } else {
              mixT = s * 0.2;
              nh = hh * (1 - 0.35 * s);
            }
          case Tool.finger:
            mixT = s * 0.35 * (wet > 0.15 ? 1 : wet / 0.15 * 0.4 + 0.0);
            nh = hh * (1 - s * 0.08);
        }
        if (mixT > 0) {
          a[i3] += (c0 - a[i3]) * mixT;
          a[i3 + 1] += (c1 - a[i3 + 1]) * mixT;
          a[i3 + 2] += (c2 - a[i3 + 2]) * mixT;
        }
        height[i] = nh > 3.2 ? 3.2 : nh;
      }
    }

    final area = math.pi * r * r;
    if (pw > 0) {
      var k = (pw / area) * 0.35 * (isFinger ? 1.6 : 1.0) * (1 - load * 0.6);
      if (k > 0.6) k = 0.6;
      col[0] += (p0 / pw - col[0]) * k;
      col[1] += (p1 / pw - col[1]) * k;
      col[2] += (p2 / pw - col[2]) * k;
      if (!isFinger) brush.load = math.min(1.0, brush.load + pw / area * 0.05);
    }
    if (!isFinger) {
      brush.load = math.max(0.0, brush.load - depSum / (area * 55));
    }
    _mark(x0 - 1, y0 - 1, x1 + 1, y1 + 1);
  }

  /// Paletin kenarına tüpten sıkılmış kalın bir boya damlası koyar.
  void blob(double cx, double cy, double r, Float32List col) {
    final rnd = math.Random();
    final x0 = math.max(0, (cx - r * 1.3).floor()), x1 = math.min(w - 1, (cx + r * 1.3).ceil());
    final y0 = math.max(0, (cy - r * 1.3).floor()), y1 = math.min(h - 1, (cy + r * 1.3).ceil());
    final wob = List.generate(8, (_) => 0.85 + rnd.nextDouble() * 0.3);
    for (var py = y0; py <= y1; py++) {
      for (var px = x0; px <= x1; px++) {
        final ddx = px - cx, ddy = py - cy;
        final ang = math.atan2(ddy, ddx);
        final seg = ((ang + math.pi) / (2 * math.pi) * 8).floor() % 8;
        final rr = r * wob[seg];
        final d = math.sqrt(ddx * ddx + ddy * ddy) / rr;
        if (d > 1) continue;
        final i = py * w + px, i3 = i * 3;
        a[i3] = col[0];
        a[i3 + 1] = col[1];
        a[i3 + 2] = col[2];
        final dome = math.sqrt(1 - d * d) * 2.6 + math.sin(ang * 3 + d * 6) * 0.08;
        height[i] = math.max(height[i], dome);
      }
    }
    _mark(x0 - 1, y0 - 1, x1 + 1, y1 + 1);
  }

  // ---------------------------------------------------------------- çizim

  void _render(int x0, int y0, int x1, int y1) {
    x0 = math.max(0, x0);
    y0 = math.max(0, y0);
    x1 = math.min(w - 1, x1);
    y1 = math.min(h - 1, y1);
    for (var y = y0; y <= y1; y++) {
      final yu = y > 0 ? y - 1 : y, yd = y < h - 1 ? y + 1 : y;
      for (var x = x0; x <= x1; x++) {
        final xl = x > 0 ? x - 1 : x, xr = x < w - 1 ? x + 1 : x;
        final i = y * w + x;
        final gx = (height[y * w + xr] + tex[y * w + xr]) - (height[y * w + xl] + tex[y * w + xl]);
        final gy = (height[yd * w + x] + tex[yd * w + x]) - (height[yu * w + x] + tex[yu * w + x]);
        final diff = -(gx + gy) * 0.55; // ışık sol üstten
        var shade = 1 + diff * 1.5;
        if (shade < 0.55) shade = 0.55;
        if (shade > 1.4) shade = 1.4;
        var spec = 0.0;
        if (height[i] > 0.08 && diff > 0.12) {
          final t = diff - 0.12;
          spec = t * t * 900;
          if (spec > 110) spec = 110;
        }
        final i3 = i * 3, i4 = i * 4;
        final r = _ExpLut.get(a[i3]) * shade + spec;
        final g = _ExpLut.get(a[i3 + 1]) * shade + spec;
        final b = _ExpLut.get(a[i3 + 2]) * shade + spec;
        rgba[i4] = r > 255 ? 255 : r.toInt();
        rgba[i4 + 1] = g > 255 ? 255 : g.toInt();
        rgba[i4 + 2] = b > 255 ? 255 : b.toInt();
        rgba[i4 + 3] = 255;
      }
    }
  }

  /// Değişen bölgeyi piksele çevirir ve ekrandaki görüntüyü yeniler.
  void commit() {
    if (_dx1 >= _dx0) {
      _render(_dx0, _dy0, _dx1, _dy1);
      _dx0 = _dy0 = 1 << 30;
      _dx1 = _dy1 = -1;
    }
    if (_decoding) {
      _pending = true;
      return;
    }
    _decoding = true;
    ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, (img) {
      image?.dispose();
      image = img;
      _decoding = false;
      notifyListeners();
      if (_pending) {
        _pending = false;
        commit();
      }
    });
  }

  /// Resmin tamamını PNG olarak verir.
  Future<Uint8List> toPng() async {
    final img = await toImage();
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return data!.buffer.asUint8List();
  }

  Future<ui.Image> toImage() {
    _render(0, 0, w - 1, h - 1);
    final c = Completer<ui.Image>();
    ui.decodeImageFromPixels(Uint8List.fromList(rgba), w, h, ui.PixelFormat.rgba8888, c.complete);
    return c.future;
  }
}
