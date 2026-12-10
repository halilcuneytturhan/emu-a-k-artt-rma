import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../engine/paint_surface.dart';

/// Tuval şekli ve çözünürlüğü.
class CanvasFormat {
  const CanvasFormat(this.name, this.w, this.h);
  final String name;
  final int w, h;
  double get aspect => w / h;

  static const landscape = CanvasFormat('Yatay', 1600, 1200);
  static const portrait = CanvasFormat('Dikey', 1200, 1600);
  static const square = CanvasFormat('Kare', 1400, 1400);
  static const all = [portrait, landscape, square];

  /// Eski sürümde kaydedilmiş resimler.
  static const legacy = CanvasFormat('Yatay', 1024, 768);
}

/// Galerideki bir resim.
class Artwork {
  Artwork(
    this.id,
    this.thumb,
    this.modified, [
    this.format = CanvasFormat.landscape,
  ]);
  final String id;
  final File thumb;
  final DateTime modified;
  final CanvasFormat format;
}

/// Resimleri cihazda saklar: her resim için ıslak boya durumu (.paint)
/// ve galeri için küçük önizleme (.png).
class ArtworkStore extends ChangeNotifier {
  Directory? _dir;

  Future<Directory> get dir async {
    if (_dir != null) return _dir!;
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/artworks');
    if (!d.existsSync()) d.createSync(recursive: true);
    return _dir = d;
  }

  /// Tanıtım bir kez gösterildi mi?
  Future<bool> tourSeen() async =>
      File('${(await dir).parent.path}/tour_seen').existsSync();

  Future<void> markTourSeen() async {
    await File('${(await dir).parent.path}/tour_seen').writeAsString('1');
  }

  String newId() => DateTime.now().millisecondsSinceEpoch.toString();

  Future<List<Artwork>> list() async {
    final d = await dir;
    final items = <Artwork>[];
    for (final f in d.listSync().whereType<File>()) {
      if (!f.path.endsWith('.png')) continue;
      final id = f.uri.pathSegments.last.replaceAll('.png', '');
      items.add(Artwork(id, f, f.statSync().modified, _formatOf(d, id)));
    }
    items.sort((a, b) => b.modified.compareTo(a.modified));
    return items;
  }

  /// Resmin boyutu: yanındaki .size dosyasından; yoksa eski sürüm boyutu.
  CanvasFormat _formatOf(Directory d, String id) {
    final f = File('${d.path}/$id.size');
    if (!f.existsSync()) return CanvasFormat.legacy;
    final p = f.readAsStringSync().split('x');
    final w = int.tryParse(p.first) ?? 1024, h = int.tryParse(p.last) ?? 768;
    for (final c in CanvasFormat.all) {
      if (c.w == w && c.h == h) return c;
    }
    return CanvasFormat('Özel', w, h);
  }

  /// Paleti resimle birlikte saklar (kaldığın karışımlar kaybolmasın).
  Future<void> savePalette(String id, PaintSurface p) async {
    final d = await dir;
    final data = await compute(PaintSurface.encode, p.snapshot());
    await File('${d.path}/$id.palette').writeAsBytes(data, flush: true);
    p.dirty = false;
  }

  /// Kayıtlı paleti, boyutu aynıysa geri yükler.
  Future<bool> loadPalette(String id, PaintSurface p) async {
    final d = await dir;
    final f = File('${d.path}/$id.palette');
    if (!f.existsSync()) return false;
    final res = await compute(_decode, (await f.readAsBytes(), p.w, p.h));
    if (res == null) return false;
    p.restore(res.$1, res.$2);
    return true;
  }

  Future<void> save(String id, PaintSurface s) async {
    final d = await dir;
    final png = await s.toPng();
    final data = await compute(PaintSurface.encode, s.snapshot());
    await File('${d.path}/$id.paint').writeAsBytes(data, flush: true);
    await File('${d.path}/$id.size').writeAsString('${s.w}x${s.h}');
    await File('${d.path}/$id.png').writeAsBytes(png, flush: true);
    s.dirty = false;
    notifyListeners();
  }

  Future<bool> load(String id, PaintSurface s) async {
    final d = await dir;
    final f = File('${d.path}/$id.paint');
    if (!f.existsSync()) return false;
    final bytes = await f.readAsBytes();
    final res = await compute(_decode, (bytes, s.w, s.h));
    if (res == null) return false;
    s.restore(res.$1, res.$2);
    return true;
  }

  Future<void> delete(String id) async {
    final d = await dir;
    for (final ext in ['paint', 'png', 'palette', 'size']) {
      final f = File('${d.path}/$id.$ext');
      if (f.existsSync()) await f.delete();
    }
    notifyListeners();
  }

  Future<String> duplicate(String id) async {
    final d = await dir;
    final nid = newId();
    for (final ext in ['paint', 'png', 'palette', 'size']) {
      final f = File('${d.path}/$id.$ext');
      if (f.existsSync()) await f.copy('${d.path}/$nid.$ext');
    }
    notifyListeners();
    return nid;
  }
}

(Float32List, Float32List)? _decode((Uint8List, int, int) p) =>
    PaintSurface.decode(p.$1, p.$2, p.$3);
