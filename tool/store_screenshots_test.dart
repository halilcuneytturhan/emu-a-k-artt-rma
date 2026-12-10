// App Store ekran görüntülerini üretir:
//   flutter test tool/store_screenshots_test.dart
// Çıktı: store_assets/screenshots/ (iPhone 6.9" 1320×2868, iPad 13" 2752×2064)
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:emupaint/data/artwork_store.dart';
import 'package:emupaint/engine/brush.dart';
import 'package:emupaint/engine/paint_surface.dart';
import 'package:emupaint/main.dart';
import 'package:emupaint/screens/studio_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const out = 'store_assets/screenshots';
final tmp = Directory.systemTemp.createTempSync('emupaint_shots');

Float32List col(int hex) {
  final c = Color(0xFF000000 | hex);
  return Float32List.fromList([
    toAbsorbance(c.r),
    toAbsorbance(c.g),
    toAbsorbance(c.b),
  ]);
}

/// Örnek resimler: 0 = şehir ve deniz, 1 = gün batımı ve çiçekler.
void paintScene(PaintSurface s, int kind) {
  final b = Brush();
  final rnd = math.Random(3 + kind);
  final kx = s.w / 1024, ky = s.h / 768;
  void line(int c, double r, List<List<double>> pts, {Tool tool = Tool.round}) {
    b.tool = tool;
    b.loadPaint(col(c));
    final st = Stroke(s, b, pts[0][0] * kx, pts[0][1] * ky, r * kx);
    for (final p in pts.skip(1)) {
      st.moveTo(p[0] * kx, p[1] * ky);
    }
  }

  List<List<double>> seg(
    double x0,
    double y0,
    double x1,
    double y1, [
    int n = 30,
  ]) => [
    for (var i = 0; i <= n; i++)
      [
        x0 + (x1 - x0) * i / n + rnd.nextDouble() * 1.5,
        y0 + (y1 - y0) * i / n + rnd.nextDouble() * 1.5,
      ],
  ];
  if (kind == 0) {
    for (var y = 10.0; y < 470; y += 22) {
      line(
        0x9DB0E0,
        16,
        seg(0, y, 1024, y + rnd.nextDouble() * 6),
        tool: Tool.flat,
      );
    }
    for (var y = 480.0; y < 768; y += 22) {
      line(0x4559A8, 16, seg(0, y, 1024, y), tool: Tool.flat);
    }
    final cols = [0x2B3448, 0xEDE0B8, 0x8FA2C2, 0xE8CDA0, 0x5D7390];
    var x = 40.0;
    while (x < 970) {
      final w = 45 + rnd.nextDouble() * 45, top = 110 + rnd.nextDouble() * 230;
      final c = cols[rnd.nextInt(cols.length)];
      for (var xx = x; xx < x + w; xx += 12) {
        line(c, 9, seg(xx, top, xx, 470, 40), tool: Tool.flat);
      }
      final dark = c == 0x2B3448 || c == 0x5D7390;
      for (var wy = top + 20; wy < 440; wy += 24) {
        for (var wx = x + 10; wx < x + w - 8; wx += 16) {
          if (rnd.nextDouble() < 0.6)
            line(dark ? 0xF2E58A : 0x6E7F99, 3.5, seg(wx, wy, wx + 7, wy, 4));
        }
      }
      if (rnd.nextBool())
        line(0x1E1E24, 3, seg(x + w / 2, top - 50, x + w / 2, top, 10));
      x += w + 12 + rnd.nextDouble() * 20;
    }
    for (final bx in [30.0, 330.0, 600.0, 830.0]) {
      for (var yy = 420.0; yy < 470; yy += 9) {
        line(0xC9553A, 6, seg(bx, yy, bx + 110, yy, 20));
      }
    }
    for (final cl in [
      [150.0, 70.0],
      [480.0, 45.0],
      [800.0, 90.0],
    ]) {
      for (var k = 0; k < 4; k++) {
        line(0xFAFAF6, 14, [
          for (var i = 0; i <= 24; i++)
            [cl[0] + i * 7.0, cl[1] + math.sin(i * 0.8 + k) * 10 + k * 8],
        ]);
      }
    }
    for (var i = 0; i < 80; i++) {
      final wx = rnd.nextDouble() * 980, wy = 500 + rnd.nextDouble() * 250;
      line(
        [0xEDE0B8, 0x9DB0E0, 0x2B3448, 0xFAFAF6][i % 4],
        4.5,
        seg(wx, wy, wx + 30 + rnd.nextDouble() * 30, wy, 8),
      );
    }
    line(0xD7261E, 6, seg(250, 610, 300, 610, 8));
    line(0xFAFAF6, 5, seg(255, 600, 290, 600, 8));
  } else {
    final sky = [0xF6C36B, 0xF3A65A, 0xE9845A, 0xD9675E, 0xB65A70];
    for (var y = 10.0; y < 420; y += 20) {
      line(
        sky[(y / 85).floor().clamp(0, 4)],
        15,
        seg(0, y, 1024, y + rnd.nextDouble() * 5),
        tool: Tool.flat,
      );
    }
    for (var a = 0.0; a < math.pi * 2; a += 0.35) {
      line(0xFFF1B8, 12, [
        for (var r = 0.0; r <= 70; r += 7)
          [700 + math.cos(a) * r, 300 + math.sin(a) * r],
      ]);
    }
    for (var y = 420.0; y < 768; y += 20) {
      line(
        y < 520 ? 0x6E8B3D : 0x4F6B2A,
        15,
        seg(0, y, 1024, y),
        tool: Tool.flat,
      );
    }
    for (var i = 0; i < 26; i++) {
      final fx = 40 + rnd.nextDouble() * 940, fy = 500 + rnd.nextDouble() * 230;
      final c = [0xFAFAF6, 0xF2B8D0, 0xF5D21F, 0xE9845A][i % 4];
      line(
        0x3E5A22,
        4,
        seg(fx, fy, fx + rnd.nextDouble() * 10 - 5, fy + 60, 10),
      );
      for (var a = 0.0; a < math.pi * 2; a += math.pi / 3) {
        line(c, 9, [
          for (var r = 2.0; r <= 20; r += 4)
            [fx + math.cos(a) * r, fy + math.sin(a) * r],
        ]);
      }
      line(0xF5D21F, 6, seg(fx - 2, fy, fx + 2, fy, 3));
    }
  }
}

void paintPaletteMixes(PaintSurface p) {
  final b = Brush();
  final mixes = [
    [0x9DB0E0, 0.31, 0.42],
    [0x4559A8, 0.51, 0.40],
    [0xEDE0B8, 0.71, 0.42],
    [0x2B3448, 0.33, 0.64],
    [0xC9553A, 0.53, 0.66],
  ];
  for (final m in mixes) {
    b.loadPaint(col(m[0] as int));
    final x = (m[1] as double) * p.w,
        y = (m[2] as double) * p.h,
        r = math.min(p.w, p.h) * 0.06;
    final st = Stroke(p, b, x - p.w * 0.07, y - p.h * 0.06, r);
    for (var i = 0; i <= 12; i++) {
      st.moveTo(
        x - p.w * 0.07 + (i.isEven ? p.w * 0.14 : 0),
        y - p.h * 0.06 + i * p.h * 0.01,
      );
    }
  }
}

class DemoStore extends ArtworkStore {
  DemoStore(this.items, {this.tour = false});
  final List<Artwork> items;
  final bool tour; // tanıtım gösterilsin mi
  @override
  Future<bool> tourSeen() async => !tour;
  @override
  Future<void> markTourSeen() async {}
  @override
  Future<List<Artwork>> list() async => items;
  @override
  Future<bool> load(String id, PaintSurface s) async {
    paintScene(s, int.parse(id));
    s.commit();
    s.dirty = false;
    return true;
  }

  @override
  Future<bool> loadPalette(String id, PaintSurface p) async {
    paintPaletteMixes(p);
    p.commit();
    p.dirty = false;
    return true;
  }

  @override
  Future<void> save(String id, PaintSurface s) async {}
  @override
  Future<void> savePalette(String id, PaintSurface p) async {}
}

/// Uygulama sistem yazı tipini kullanır (iOS: San Francisco, Android: Roboto).
/// San Francisco yalnızca Apple cihazlarda bulunduğu için burada Android
/// görünümüyle (Roboto) çekilir; iOS'a özgü görüntüler simülatörde alınmalı.
Future<void> loadFonts() async {
  var dir = File(Platform.resolvedExecutable).parent;
  while (!Directory('${dir.path}/material_fonts').existsSync() &&
      dir.parent.path != dir.path) {
    dir = dir.parent;
  }
  final fonts = '${dir.path}/material_fonts';
  ByteData read(String f) =>
      ByteData.sublistView(File('$fonts/$f').readAsBytesSync());
  final roboto = FontLoader('Roboto');
  for (final f in ['Regular', 'Medium', 'Bold', 'Black']) {
    roboto.addFont(Future.value(read('Roboto-$f.ttf')));
  }
  await roboto.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(Future.value(read('MaterialIcons-Regular.otf')))).load();
}

Future<void> shot(WidgetTester t, String name, double pr) async {
  for (var i = 0; i < 4; i++) {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
    await t.pump(const Duration(milliseconds: 300));
  }
  final ro = t.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('root')),
  );
  final img = await t.runAsync(() => ro.toImage(pixelRatio: pr));
  final b = await t.runAsync(
    () => img!.toByteData(format: ui.ImageByteFormat.png),
  );
  Directory(out).createSync(recursive: true);
  File('$out/$name.png').writeAsBytesSync(b!.buffer.asUint8List());
}

void main() {
  setUpAll(loadFonts);

  test('kapak resimleri', () async {
    for (final k in [0, 1]) {
      final s = PaintSurface(1024, 768, kind: SurfaceKind.linen);
      paintScene(s, k);
      File('${tmp.path}/thumb$k.png').writeAsBytesSync(await s.toPng());
    }
    final p = PaintSurface(600, 800, kind: SurfaceKind.linen);
    paintScene(p, 1);
    File('${tmp.path}/thumb2.png').writeAsBytesSync(await p.toPng());
  });

  for (final v in [
    ('ipad_9_dikey', const Size(2064, 2752), 2.0, CanvasFormat.portrait),
    ('ipad_mini_dikey', const Size(1488, 2266), 2.0, CanvasFormat.portrait),
  ]) {
    testWidgets(v.$1, (t) async {
      t.view.physicalSize = v.$2;
      t.view.devicePixelRatio = v.$3;
      await t.pumpWidget(
        RepaintBoundary(
          key: const Key('root'),
          child: EmuPaintApp(
            store: DemoStore([]),
            home: StudioScreen(
              store: DemoStore([]),
              artworkId: '1',
              format: v.$4,
            ),
          ),
        ),
      );
      await t.runAsync(() async {
        await precacheImage(
          const AssetImage('assets/brand/mark.png'),
          t.element(find.byType(Scaffold)),
        );
      });
      await shot(t, v.$1, v.$3);
    });
  }

  testWidgets('iphone yatay', (t) async {
    t.view.physicalSize = const Size(2868, 1320);
    t.view.devicePixelRatio = 3.0;
    await t.pumpWidget(
      RepaintBoundary(
        key: const Key('root'),
        child: EmuPaintApp(
          store: DemoStore([]),
          home: StudioScreen(
            store: DemoStore([]),
            artworkId: '1',
            format: CanvasFormat.landscape,
          ),
        ),
      ),
    );
    await t.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/brand/mark.png'),
        t.element(find.byType(Scaffold)),
      );
    });
    await shot(t, 'iphone_8_yatay', 3.0);
    await t.tap(find.byTooltip('Odak modu'));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'iphone_11_yatay_odak', 3.0);
  });

  for (final dev in [
    ('iphone', const Size(1320, 2868), 3.0),
    ('ipad', const Size(2752, 2064), 2.0),
  ]) {
    testWidgets('${dev.$1} galeri', (t) async {
      t.view.physicalSize = dev.$2;
      t.view.devicePixelRatio = dev.$3;
      final items = [
        Artwork('0', File('${tmp.path}/thumb0.png'), DateTime(2026, 12, 10)),
        Artwork('1', File('${tmp.path}/thumb1.png'), DateTime(2026, 12, 7)),
        Artwork(
          '2',
          File('${tmp.path}/thumb2.png'),
          DateTime(2026, 12, 5),
          CanvasFormat.portrait,
        ),
      ];
      await t.pumpWidget(
        RepaintBoundary(
          key: const Key('root'),
          child: EmuPaintApp(store: DemoStore(items)),
        ),
      );
      await t.runAsync(() async {
        final ctx = t.element(find.byType(Scaffold));
        await precacheImage(const AssetImage('assets/brand/wordmark.png'), ctx);
        for (final a in items) {
          await precacheImage(FileImage(a.thumb), ctx);
        }
      });
      await shot(t, '${dev.$1}_1_galeri', dev.$3);
      await t.tap(find.text('Yeni resim'));
      await t.pump(const Duration(milliseconds: 500));
      await shot(t, '${dev.$1}_10_tuval_sec', dev.$3);
    });

    testWidgets('${dev.$1} yeni resim', (t) async {
      t.view.physicalSize = dev.$2;
      t.view.devicePixelRatio = dev.$3;
      await t.pumpWidget(
        RepaintBoundary(
          key: const Key('root'),
          child: EmuPaintApp(
            store: DemoStore([]),
            home: StudioScreen(store: DemoStore([])),
          ),
        ),
      );
      await t.runAsync(() async {
        await precacheImage(
          const AssetImage('assets/brand/mark.png'),
          t.element(find.byType(Scaffold)),
        );
      });
      await shot(t, '${dev.$1}_4_yeni_resim', dev.$3);
    });

    testWidgets('${dev.$1} tanıtım', (t) async {
      t.view.physicalSize = dev.$2;
      t.view.devicePixelRatio = dev.$3;
      final store = DemoStore([], tour: true);
      await t.pumpWidget(
        RepaintBoundary(
          key: const Key('root'),
          child: EmuPaintApp(
            store: store,
            home: StudioScreen(store: store),
          ),
        ),
      );
      await t.runAsync(() async {
        await precacheImage(
          const AssetImage('assets/brand/mark.png'),
          t.element(find.byType(Scaffold)),
        );
      });
      await shot(t, '${dev.$1}_5_tanitim_1', dev.$3);
      await t.tap(find.text('İleri'));
      await shot(t, '${dev.$1}_6_tanitim_2', dev.$3);
    });

    for (final k in [0, 1]) {
      testWidgets('${dev.$1} stüdyo $k', (t) async {
        t.view.physicalSize = dev.$2;
        t.view.devicePixelRatio = dev.$3;
        await t.pumpWidget(
          RepaintBoundary(
            key: const Key('root'),
            child: EmuPaintApp(
              store: DemoStore([]),
              home: StudioScreen(
                store: DemoStore([]),
                artworkId: '$k',
                format: CanvasFormat.landscape,
              ),
            ),
          ),
        );
        await t.runAsync(() async {
          await precacheImage(
            const AssetImage('assets/brand/mark.png'),
            t.element(find.byType(Scaffold)),
          );
        });
        await shot(t, '${dev.$1}_${k + 2}_studyo', dev.$3);
        if (k == 0) {
          await t.tap(find.byTooltip('Odak modu'));
          await t.pump(const Duration(milliseconds: 400));
          await shot(t, '${dev.$1}_7_odak_modu', dev.$3);
        }
      });
    }
  }
}
