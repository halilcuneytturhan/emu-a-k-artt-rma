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
    // keten tuvalin zemini düz renk: piksel başına saklamaya gerek yok (bellek)
    if (kind == SurfaceKind.wood) a0 = Float32List(n * 3);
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
  Float32List? a0; // boş yüzeyin rengi (ahşap); keten için [base]
  final Float32List base = Float32List.fromList([
    toAbsorbance(0.945),
    toAbsorbance(0.925),
    toAbsorbance(0.875),
  ]);
  late Float32List height; // boya kalınlığı (kabartma)
  late Float32List tex; // keten / ahşap dokusu
  late Uint8List rgba;

  /// Ekranda gösterilen görüntü, karolara bölünmüş halde: bir vuruşta
  /// sadece değişen karolar yeniden oluşturulur.
  static const int tile = 128;
  late final int tilesX = (w + tile - 1) ~/ tile,
      tilesY = (h + tile - 1) ~/ tile;
  late final List<ui.Image?> tiles = List.filled(tilesX * tilesY, null);
  final Set<int> _dirtyTiles = {};
  final Set<int> _decodingTiles = {};
  bool _notifyScheduled = false;

  /// Karonun yüzeydeki dikdörtgeni.
  ui.Rect tileRect(int t) {
    final tx = t % tilesX, ty = t ~/ tilesX;
    final x0 = tx * tile, y0 = ty * tile;
    return ui.Rect.fromLTWH(
      x0.toDouble(),
      y0.toDouble(),
      (math.min(w, x0 + tile) - x0).toDouble(),
      (math.min(h, y0 + tile) - y0).toDouble(),
    );
  }

  int _dx0 = 1 << 30, _dy0 = 1 << 30, _dx1 = -1, _dy1 = -1;
  // Geçmiş: her vuruş, değiştirdiği karoların önceki halini (16 bit'e
  // sıkıştırılmış) saklar. Böylece büyük tuvalde de bellek az kullanılır.
  final List<Map<int, (Uint16List, Uint16List)>> _undo = [];
  final List<Map<int, (Uint16List, Uint16List)>> _redo = [];
  Map<int, (Uint16List, Uint16List)>? _frame;
  static const int _maxUndo = 30;

  (Uint16List, Uint16List) _saveTile(int t) {
    final r = tileRect(t);
    final x0 = r.left.toInt(), y0 = r.top.toInt();
    final tw = r.width.toInt(), th = r.height.toInt();
    final qa = Uint16List(tw * th * 3), qh = Uint16List(tw * th);
    for (var y = 0; y < th; y++) {
      for (var x = 0; x < tw; x++) {
        final i = (y0 + y) * w + x0 + x, k = y * tw + x;
        final hv = height[i] * 16000;
        qh[k] = hv <= 0 ? 0 : (hv >= 65535 ? 65535 : hv.round());
        for (var c = 0; c < 3; c++) {
          final av = a[i * 3 + c] * 8000;
          qa[k * 3 + c] = av <= 0 ? 0 : (av >= 65535 ? 65535 : av.round());
        }
      }
    }
    return (qa, qh);
  }

  void _loadTile(int t, (Uint16List, Uint16List) d) {
    final r = tileRect(t);
    final x0 = r.left.toInt(), y0 = r.top.toInt();
    final tw = r.width.toInt(), th = r.height.toInt();
    final (qa, qh) = d;
    for (var y = 0; y < th; y++) {
      for (var x = 0; x < tw; x++) {
        final i = (y0 + y) * w + x0 + x, k = y * tw + x;
        height[i] = qh[k] / 16000;
        for (var c = 0; c < 3; c++) {
          a[i * 3 + c] = qa[k * 3 + c] / 8000;
        }
      }
    }
    _mark(x0 - 1, y0 - 1, x0 + tw, y0 + th);
  }

  /// Değişmek üzere olan bölgenin karolarını, bu vuruşta ilk kez
  /// dokunuluyorsa geçmişe kaydeder.
  void _touch(int x0, int y0, int x1, int y1) {
    final f = _frame;
    if (f == null) return;
    final tx0 = math.max(0, x0) ~/ tile, tx1 = math.min(w - 1, x1) ~/ tile;
    final ty0 = math.max(0, y0) ~/ tile, ty1 = math.min(h - 1, y1) ~/ tile;
    for (var ty = ty0; ty <= ty1; ty++) {
      for (var tx = tx0; tx <= tx1; tx++) {
        final t = ty * tilesX + tx;
        if (!f.containsKey(t)) f[t] = _saveTile(t);
      }
    }
  }

  Map<int, (Uint16List, Uint16List)> _swap(
    Map<int, (Uint16List, Uint16List)> f,
  ) {
    final back = <int, (Uint16List, Uint16List)>{};
    for (final e in f.entries) {
      back[e.key] = _saveTile(e.key);
      _loadTile(e.key, e.value);
    }
    return back;
  }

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
          tex[i] = weave * 0.03 + rnd.nextDouble() * 0.02;
          r = g = b = 0;
        } else {
          // cilalı ceviz: yıllık halkalar + ince lifler
          final warp = math.sin(x * 0.011) * 9 + math.sin(x * 0.037 + 1.3) * 3;
          final ring = math.sin((y + warp) * 0.11) * 0.5 + 0.5;
          final ring2 = math
              .pow(math.sin((y + warp * 1.4) * 0.043 + 2) * 0.5 + 0.5, 6)
              .toDouble();
          final fiber = math.sin(y * 1.3 + math.sin(x * 0.05) * 2) * 0.5 + 0.5;
          tex[i] = ring * 0.012 + fiber * 0.008;
          final d =
              ring * 0.05 +
              ring2 * 0.10 +
              fiber * 0.025 +
              rnd.nextDouble() * 0.012;
          r = 0.80 - d;
          g = 0.60 - d * 1.05;
          b = 0.40 - d * 1.0;
        }
        final z = a0;
        if (z != null) {
          z[i * 3] = toAbsorbance(r);
          z[i * 3 + 1] = toAbsorbance(g);
          z[i * 3 + 2] = toAbsorbance(b);
        }
      }
    }
    _fillBase();
  }

  void _fillBase() {
    final z = a0;
    if (z != null) {
      a.setAll(0, z);
    } else {
      for (var i = 0; i < w * h; i++) {
        a[i * 3] = base[0];
        a[i * 3 + 1] = base[1];
        a[i * 3 + 2] = base[2];
      }
    }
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

  /// Yeni bir vuruş başlıyor: bundan sonraki değişiklikler tek adımda geri alınır.
  void pushUndo() {
    // hiçbir şeye dokunmamış (boş) adımı tekrar kullan
    if (_frame != null &&
        _frame!.isEmpty &&
        _undo.isNotEmpty &&
        identical(_undo.last, _frame)) {
      return;
    }
    _frame = {};
    _undo.add(_frame!);
    if (_undo.length > _maxUndo) _undo.removeAt(0);
    _redo.clear();
    dirty = true;
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void undo() {
    if (_undo.isEmpty) return;
    _frame = null;
    _redo.add(_swap(_undo.removeLast()));
    _changed();
  }

  void redo() {
    if (_redo.isEmpty) return;
    _frame = null;
    _undo.add(_swap(_redo.removeLast()));
    _changed();
  }

  /// Yarım kalan vuruşu iptal et (ör. iki parmakla yakınlaştırmaya geçince).
  void revertLast() {
    if (_undo.isEmpty) return;
    _frame = null;
    _swap(_undo.removeLast());
    _changed();
  }

  void _changed() {
    dirty = true;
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
    _frame = null;
    dirty = false;
    _markAll();
    commit();
  }

  void clear() {
    pushUndo();
    _touch(0, 0, w - 1, h - 1);
    _fillBase();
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
  void dab(
    double x,
    double y,
    double dx,
    double dy,
    Brush brush,
    double r,
    Float32List col,
  ) {
    final tool = brush.tool;
    final isFinger = tool == Tool.finger;
    final water = isFinger ? 0.0 : brush.water;
    final load = isFinger ? 0.0 : brush.load;
    final bristles = brush.bristles;
    final ext = r.ceil() + 1;
    final x0 = math.max(0, (x - ext).floor()),
        x1 = math.min(w - 1, (x + ext).ceil());
    final y0 = math.max(0, (y - ext).floor()),
        y1 = math.min(h - 1, (y + ext).ceil());
    if (x0 > x1 || y0 > y1) return;
    _touch(x0, y0, x1, y1);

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
        final u = perp * invR;
        var bi = ((u + 1) * 0.5 * (Brush.bristleCount - 1)).toInt();
        if (bi < 0) bi = 0;
        if (bi >= Brush.bristleCount) bi = Brush.bristleCount - 1;
        final b = bristles[bi];
        final s = tool == Tool.knife ? f : f * (0.8 + 0.2 * b);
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
            final le = load * 1.5 > 1 ? 1.0 : load * 1.5;
            depSum += s * le * 0.9;
            // fırça izi: kenarlara doğru alçalan, kıllarla oluklu bir boya şeridi
            final uu = u * u;
            final prof = tool == Tool.flat
                ? 1 - uu * uu * uu
                : math.sqrt(1 - (uu > 1 ? 1 : uu));
            // su boyayı inceltir: daha az kabartı, altı görünen saydam katman
            final target =
                le *
                (0.35 + 1.15 * prof * (0.55 + 0.45 * b)) *
                (1 - 0.75 * water);
            final remain = hh * (1 - s * (0.3 + 0.45 * le));
            nh = remain;
            if (le > 0.03 && target > nh) nh += (target - nh) * s;
            // yeni boya, kalan boyayla miktarı oranında karışır
            final added = nh - remain;
            mixT = added <= 0 ? 0 : added / (nh < 1e-4 ? 1e-4 : nh);
          case Tool.knife:
            if (load > 0.05) {
              depSum += s * load * 0.9;
              nh = hh + (knifeLevel - hh) * s * 0.7;
              final added = nh - hh;
              mixT = added <= 0 ? s * 0.2 : added / (nh < 1e-4 ? 1e-4 : nh);
            } else {
              mixT = s * 0.2;
              nh = hh * (1 - 0.35 * s);
            }
          case Tool.finger:
            mixT = s * 0.35 * (wet > 0.15 ? 1 : wet / 0.15 * 0.4);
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
      var k =
          (pw / area) *
          0.6 *
          (isFinger ? 1.4 : 1.0) *
          (1 - load * 0.7) *
          (1 + water);
      if (k > 0.6) k = 0.6;
      col[0] += (p0 / pw - col[0]) * k;
      col[1] += (p1 / pw - col[1]) * k;
      col[2] += (p2 / pw - col[2]) * k;
      // Boyalı ya da ıslak fırça tuvalden boya toplar. Bezle silinmiş kuru
      // fırça toplamaz: yoksa birkaç vuruşta yeniden dolup boyamaya devam
      // eder (bez çalışmıyor gibi görünür).
      if (!isFinger && (brush.load >= 0.03 || water > 0)) {
        brush.load = math.min(1.0, brush.load + pw / area * 0.05);
      }
    }
    if (!isFinger) {
      brush.load = math.max(0.0, brush.load - depSum / (area * 400));
      // fırçadaki su kullandıkça azalır
      if (water > 0) brush.water = math.max(0.0, water - 0.004);
    }
    _mark(x0 - 4, y0 - 4, x1 + 4, y1 + 4);
  }

  /// Paletin kenarına tüpten sıkılmış kalın bir boya damlası koyar.
  void blob(double cx, double cy, double r, Float32List col) {
    final rnd = math.Random();
    const n = 12;
    final wob = List.generate(n, (_) => 0.82 + rnd.nextDouble() * 0.3);
    final spin = rnd.nextDouble() * math.pi * 2;
    // tüpten sıkılan boyanın kıvrılan ucu
    dirty = true;
    final tipX = cx + (rnd.nextDouble() - 0.5) * r * 0.5, tipY = cy - r * 0.15;
    final ext = r * 1.3;
    final x0 = math.max(0, (cx - ext).floor()),
        x1 = math.min(w - 1, (cx + ext).ceil());
    final y0 = math.max(0, (cy - ext).floor()),
        y1 = math.min(h - 1, (cy + ext).ceil());
    _touch(x0, y0, x1, y1);
    for (var py = y0; py <= y1; py++) {
      for (var px = x0; px <= x1; px++) {
        final ddx = px - cx, ddy = py - cy;
        final ang = math.atan2(ddy, ddx);
        // kenar düzensizliği: komşu dilimler arasında yumuşak geçiş
        final t = (ang + math.pi) / (2 * math.pi) * n;
        final k0 = t.floor() % n, k1 = (k0 + 1) % n;
        final ft = t - t.floor();
        final sm = ft * ft * (3 - 2 * ft);
        final rr = r * (wob[k0] + (wob[k1] - wob[k0]) * sm);
        final d = math.sqrt(ddx * ddx + ddy * ddy) / rr;
        if (d > 1) continue;
        final i = py * w + px, i3 = i * 3;
        a[i3] = col[0];
        a[i3 + 1] = col[1];
        a[i3 + 2] = col[2];
        final e = 1 - d * d;
        // yuvarlak kubbe + sarmal kıvrım + uçtaki tepe
        var hgt =
            math.sqrt(e) * 2.2 + math.sin(ang * 1 + d * 11 + spin) * 0.22 * e;
        final tx = px - tipX, ty = py - tipY;
        hgt += math.exp(-(tx * tx + ty * ty) / (r * r * 0.06)) * 0.9;
        if (hgt > height[i]) height[i] = hgt;
      }
    }
    _mark(x0 - 4, y0 - 4, x1 + 4, y1 + 4);
  }

  // ---------------------------------------------------------------- çizim

  // Işık sol üstten gelir. Normal: Sobel ile yumuşatılmış eğim.
  static const double _lx = -0.45, _ly = -0.55, _lz = 0.70;
  static final double _hx = _lx / _hn, _hy = _ly / _hn, _hz = (_lz + 1) / _hn;
  static double get _hn =>
      math.sqrt(_lx * _lx + _ly * _ly + (_lz + 1) * (_lz + 1));

  bool get _varnish => kind == SurfaceKind.wood;

  void _render(int x0, int y0, int x1, int y1) {
    x0 = math.max(0, x0);
    y0 = math.max(0, y0);
    x1 = math.min(w - 1, x1);
    y1 = math.min(h - 1, y1);
    final hgt = height, tx = tex, z0 = a0;
    final base0 = base[0], base1 = base[1], base2 = base[2];
    double ht(int x, int y) {
      if (x < 0) x = 0;
      if (x >= w) x = w - 1;
      if (y < 0) y = 0;
      if (y >= h) y = h - 1;
      final k = y * w + x;
      return hgt[k] + tx[k];
    }

    const bump = 1.8;
    final lenL = math.sqrt(_lx * _lx + _ly * _ly + _lz * _lz);
    final lx = _lx / lenL, ly = _ly / lenL, lz = _lz / lenL;
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final i = y * w + x;
        final tl = ht(x - 1, y - 1), t = ht(x, y - 1), tr = ht(x + 1, y - 1);
        final l = ht(x - 1, y), r = ht(x + 1, y);
        final bl = ht(x - 1, y + 1), bm = ht(x, y + 1), br = ht(x + 1, y + 1);
        final gx = ((tr + 2 * r + br) - (tl + 2 * l + bl)) * 0.125 * bump;
        final gy = ((bl + 2 * bm + br) - (tl + 2 * t + tr)) * 0.125 * bump;
        final inv = 1 / math.sqrt(gx * gx + gy * gy + 1);
        final nx = -gx * inv, ny = -gy * inv, nz = inv;
        // dağınık ışık: düz yüzey = 1
        var shade = (nx * lx + ny * ly + nz * lz) / lz;
        if (shade < 0.45) shade = 0.45;
        if (shade > 1.35) shade = 1.35;
        // ıslak boyanın parlaması (Blinn-Phong)
        final hh = hgt[i];
        var spec = 0.0;
        if (hh > 0.04 || _varnish) {
          var nh = nx * _hx + ny * _hy + nz * _hz;
          if (nh > 0.9) {
            nh = (nh - 0.9) * 10; // 0..1
            final gloss = hh > 0.5
                ? 1.0
                : (_varnish && hh < 0.15 ? 0.35 : hh * 2);
            spec = nh * nh * nh * nh * 150 * gloss;
          }
        }
        // kalın boyanın sağ alta düşen gölgesi
        final occ = ht(x - 3, y - 3) - (hh + tx[i]) - 0.2;
        if (occ > 0) shade *= 1 - (occ > 1 ? 1 : occ) * 0.3;

        final i3 = i * 3, i4 = i * 4;
        // ince boya altındaki zemini kısmen gösterir
        var cov = hh * 8;
        if (cov > 1) cov = 1;
        final double b0, b1, b2;
        if (z0 != null) {
          b0 = z0[i3];
          b1 = z0[i3 + 1];
          b2 = z0[i3 + 2];
        } else {
          b0 = base0;
          b1 = base1;
          b2 = base2;
        }
        final ar = b0 + (a[i3] - b0) * cov;
        final ag = b1 + (a[i3 + 1] - b1) * cov;
        final ab = b2 + (a[i3 + 2] - b2) * cov;
        final cr = _ExpLut.get(ar) * shade + spec;
        final cg = _ExpLut.get(ag) * shade + spec;
        final cb = _ExpLut.get(ab) * shade + spec;
        rgba[i4] = cr > 255 ? 255 : cr.toInt();
        rgba[i4 + 1] = cg > 255 ? 255 : cg.toInt();
        rgba[i4 + 2] = cb > 255 ? 255 : cb.toInt();
        rgba[i4 + 3] = 255;
      }
    }
  }

  /// Değişen bölgeyi piksele çevirir ve ekrandaki görüntüyü yeniler.
  void commit() {
    if (_dx1 >= _dx0) {
      final x0 = math.max(0, _dx0), y0 = math.max(0, _dy0);
      final x1 = math.min(w - 1, _dx1), y1 = math.min(h - 1, _dy1);
      _render(x0, y0, x1, y1);
      for (var ty = y0 ~/ tile; ty <= y1 ~/ tile; ty++) {
        for (var tx = x0 ~/ tile; tx <= x1 ~/ tile; tx++) {
          _dirtyTiles.add(ty * tilesX + tx);
        }
      }
      _dx0 = _dy0 = 1 << 30;
      _dx1 = _dy1 = -1;
    }
    for (final t in _dirtyTiles.toList()) {
      if (_decodingTiles.contains(t)) continue; // bitince yeniden denenir
      _dirtyTiles.remove(t);
      _decodeTile(t);
    }
  }

  void _decodeTile(int t) {
    final r = tileRect(t);
    final tw = r.width.toInt(), th = r.height.toInt();
    final x0 = r.left.toInt(), y0 = r.top.toInt();
    final buf = Uint8List(tw * th * 4);
    for (var y = 0; y < th; y++) {
      final src = ((y0 + y) * w + x0) * 4;
      buf.setRange(y * tw * 4, (y + 1) * tw * 4, rgba, src);
    }
    _decodingTiles.add(t);
    ui.decodeImageFromPixels(buf, tw, th, ui.PixelFormat.rgba8888, (img) {
      tiles[t]?.dispose();
      tiles[t] = img;
      _decodingTiles.remove(t);
      if (_dirtyTiles.contains(t)) {
        _dirtyTiles.remove(t);
        _decodeTile(t);
      }
      // aynı karede biten karolar için tek bir yeniden çizim
      if (!_notifyScheduled) {
        _notifyScheduled = true;
        scheduleMicrotask(() {
          _notifyScheduled = false;
          notifyListeners();
        });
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
    ui.decodeImageFromPixels(
      Uint8List.fromList(rgba),
      w,
      h,
      ui.PixelFormat.rgba8888,
      c.complete,
    );
    return c.future;
  }
}
