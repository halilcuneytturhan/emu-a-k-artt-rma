import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/artwork_store.dart';
import '../engine/brush.dart';
import '../engine/paint_surface.dart';
import '../widgets/coach_marks.dart';
import '../widgets/studio_widgets.dart';
import '../widgets/surface_view.dart';

class TubeColor {
  const TubeColor(this.name, this.color);
  final String name;
  final Color color;

  Float32List get absorbance => Float32List.fromList([
    toAbsorbance(color.r),
    toAbsorbance(color.g),
    toAbsorbance(color.b),
  ]);
}

/// 6 temel renk + siyah + beyaz. Diğer her şey palette karıştırılır.
const tubes = [
  TubeColor('Titan beyazı', Color(0xFFF7F5EE)),
  TubeColor('Limon sarısı', Color(0xFFF5D21F)),
  TubeColor('Ateş kırmızısı', Color(0xFFD7261E)),
  TubeColor('Gül pembesi', Color(0xFFB0185A)),
  TubeColor('Gök mavisi', Color(0xFF1A8FC9)),
  TubeColor('Deniz mavisi', Color(0xFF1E3F9E)),
  TubeColor('Toprak', Color(0xFF7A4A26)),
  TubeColor('Kömür siyahı', Color(0xFF1E1E24)),
];

class StudioScreen extends StatefulWidget {
  const StudioScreen({
    super.key,
    required this.store,
    this.artworkId,
    this.format = CanvasFormat.portrait,
  });
  final ArtworkStore store;
  final String? artworkId;
  final CanvasFormat format;

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen>
    with WidgetsBindingObserver {
  final brush = Brush()..wipe();
  late final canvasSurface = PaintSurface(
    widget.format.w,
    widget.format.h,
    kind: SurfaceKind.linen,
  );
  PaintSurface? palette;
  late final String id = widget.artworkId ?? widget.store.newId();
  bool _loading = true;
  bool _saving = false;
  bool _canvasSaved = false;
  bool _sizing = false;
  Color _waterTint = const Color(0xFFBFE3F2); // temiz su
  int _dips = 0;
  bool _tour = false; // tanıtım gösteriliyor
  final _kTubes = GlobalKey(), _kPalette = GlobalKey(), _kCanvas = GlobalKey();
  final _kSide = GlobalKey(),
      _kTools = GlobalKey(); // boyut kaydırıcısı oynatılıyor
  bool _ragAnim = false;
  bool _focus = false; // odak modu: palet şerite iner, tuval büyür
  final List<Float32List> _recent = []; // son karışımlar
  Timer? _autosave;
  int? _lastTube;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    if (widget.artworkId != null) {
      await widget.store.load(id, canvasSurface);
    }
    if (mounted) setState(() => _loading = false);
    // ilk kullanımda tanıtımı göster
    if (!await widget.store.tourSeen() && mounted) {
      setState(() {
        _focus = false;
        _tour = true;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autosave?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _saveNow();
    }
  }

  Future<void> _saveNow() async {
    _autosave?.cancel();
    final p = palette;
    final paletteDirty = p != null && p.dirty;
    if ((!canvasSurface.dirty && !paletteDirty) || _saving) return;
    _saving = true;
    try {
      // boş resim galeriye düşmesin: tuvale hiç dokunulmadıysa kaydetme
      if (canvasSurface.dirty || widget.artworkId != null || _canvasSaved) {
        await widget.store.save(id, canvasSurface);
        _canvasSaved = true;
      }
      if (p != null && p.dirty) await widget.store.savePalette(id, p);
    } finally {
      _saving = false;
    }
  }

  void _scheduleSave() {
    _autosave?.cancel();
    _autosave = Timer(const Duration(seconds: 4), _saveNow);
  }

  Color get _brushColor => Color.fromARGB(
    255,
    (math.exp(-brush.color[0]) * 255).round(),
    (math.exp(-brush.color[1]) * 255).round(),
    (math.exp(-brush.color[2]) * 255).round(),
  );

  void _pickTube(int i) {
    final c = tubes[i].absorbance;
    brush.loadPaint(c);
    final p = palette;
    if (p != null) {
      _squeeze(p, i);
      p.commit();
    }
    HapticFeedback.selectionClick();
    setState(() => _lastTube = i);
  }

  /// i. tüpün boyasını paletin kenarındaki yerine sıkar.
  void _squeeze(PaintSurface p, int i) {
    final t = i / (tubes.length - 1);
    final ang = math.pi * (1.10 + 0.80 * t);
    final x = p.w * 0.53 + math.cos(ang) * p.w * 0.40;
    final y = p.h * 0.58 + math.sin(ang) * p.h * 0.44;
    p.blob(x, y, math.min(p.w * 0.058, p.h * 0.085), tubes[i].absorbance);
  }

  /// Fırçayı suya batır. Boyalı fırça suyu biraz boyar.
  void _dip() {
    brush.dip();
    if (brush.load > 0.05) {
      _waterTint = Color.lerp(_waterTint, _brushColor, 0.12)!;
    }
    HapticFeedback.lightImpact();
    setState(() => _dips++);
  }

  /// Fırçadaki rengi "son karışımlar"a ekle (aynısı varsa başa taşı).
  void _remember() {
    if (brush.load < 0.1) return;
    final c = Float32List.fromList(brush.color);
    _recent.removeWhere(
      (o) =>
          (o[0] - c[0]).abs() + (o[1] - c[1]).abs() + (o[2] - c[2]).abs() <
          0.12,
    );
    for (final t in tubes) {
      final a = t.absorbance;
      if ((a[0] - c[0]).abs() + (a[1] - c[1]).abs() + (a[2] - c[2]).abs() <
          0.12) {
        return; // saf tüp rengi karışım sayılmaz
      }
    }
    _recent.insert(0, c);
    if (_recent.length > 6) _recent.removeLast();
  }

  Color _rgb(Float32List c) => Color.fromARGB(
    255,
    (math.exp(-c[0]) * 255).round(),
    (math.exp(-c[1]) * 255).round(),
    (math.exp(-c[2]) * 255).round(),
  );

  void _setFocus(bool v) {
    if (v == _focus) return;
    HapticFeedback.lightImpact();
    setState(() => _focus = v);
  }

  void _picked() {
    _remember();
    HapticFeedback.mediumImpact();
    setState(() => _lastTube = null);
  }

  void _wipe() {
    brush.wipe();
    HapticFeedback.lightImpact();
    setState(() {
      _ragAnim = !_ragAnim;
      _lastTube = null;
    });
  }

  Future<bool> _confirm(String title, String body, String ok) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(ok),
          ),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _clearCanvas() async {
    if (await _confirm(
      'Tuvali temizle',
      'Tüm boya silinsin mi? Geri al ile dönebilirsin.',
      'Temizle',
    )) {
      canvasSurface.clear();
      _scheduleSave();
      setState(() {});
    }
  }

  void _clearPalette() {
    final p = palette;
    if (p == null) return;
    p.clear();
    // tüplerin boyaları yerinde kalsın
    for (var i = 0; i < tubes.length; i++) {
      _squeeze(p, i);
    }
    p.commit();
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: const Text('Palet temizlendi'),
          // Eylemli bildirimler Flutter'da varsayılan olarak kapanmaz;
          // araç çubuğunu kapatmasın diye birkaç saniyede kendisi gider.
          persist: false,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(label: 'Geri al', onPressed: p.undo),
        ),
      );
  }

  void _toast(String msg, {IconData icon = Icons.check_circle_rounded}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Row(
            children: [
              Icon(icon, color: Wood.accent),
              const SizedBox(width: 10),
              Text(msg),
            ],
          ),
        ),
      );
  }

  Future<void> _exportSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: const Color(0xFF3A1D0F),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Fotoğraflara kaydet'),
              onTap: () => Navigator.pop(c, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.ios_share_rounded),
              title: const Text('Paylaş'),
              onTap: () => Navigator.pop(c, 'share'),
            ),
            ListTile(
              leading: const Icon(Icons.layers_clear_outlined),
              title: const Text('Tuvali temizle'),
              onTap: () => Navigator.pop(c, 'clear'),
            ),
            ListTile(
              leading: const Icon(Icons.help_outline_rounded),
              title: const Text('Nasıl kullanılır?'),
              onTap: () => Navigator.pop(c, 'help'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'gallery':
        try {
          // Yalnız "ekleme" izni istenir (albüm için tam fotoğraf erişimi
          // istenmez): kullanıcının fotoğraflarını okumayız.
          if (!await Gal.hasPermission()) {
            if (!await Gal.requestPermission()) {
              _toast(
                'Fotoğraflar izni verilmedi. Ayarlar > EmuPaint > Fotoğraflar '
                'bölümünden izin verebilirsin.',
                icon: Icons.error_outline,
              );
              return;
            }
          }
          await Gal.putImageBytes(
            await canvasSurface.toPng(),
            name: 'emupaint_$id',
          );
          _toast('Fotoğraflara kaydedildi');
        } on GalException catch (e) {
          _toast(
            switch (e.type) {
              GalExceptionType.permissionDenied =>
                'Fotoğraflar izni verilmedi. Ayarlar > EmuPaint > Fotoğraflar '
                    'bölümünden izin verebilirsin.',
              GalExceptionType.notEnoughSpace =>
                'Cihazda yeterli yer yok, kaydedilemedi.',
              _ => 'Resim kaydedilemedi, lütfen tekrar dene.',
            },
            icon: Icons.error_outline,
          );
        }
      case 'share':
        final png = await canvasSurface.toPng();
        final dir = await getTemporaryDirectory();
        final f = File('${dir.path}/emupaint_$id.png');
        await f.writeAsBytes(png);
        if (!mounted) return;
        final box = context.findRenderObject() as RenderBox?;
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(f.path)],
            text: 'EmuPaint ile yaptım',
            sharePositionOrigin: box == null
                ? null
                : box.localToGlobal(Offset.zero) & box.size,
          ),
        );
      case 'help':
        setState(() {
          _focus = false;
          _tour = true;
        });
      case 'clear':
        await _clearCanvas();
    }
  }

  // ------------------------------------------------------------------ düzen

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, _) => _saveNow(),
      child: Scaffold(
        body: Stack(
          children: [
            SafeArea(
              child: LayoutBuilder(
                builder: (context, c) {
                  final wide =
                      c.maxWidth > c.maxHeight * 1.05 && c.maxWidth >= 560;
                  final canvas = KeyedSubtree(key: _kCanvas, child: _easel());
                  if (wide) {
                    return Column(
                      children: [
                        _topBar(),
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(child: canvas),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 260),
                                curve: Curves.easeOutCubic,
                                child: SizedBox(
                                  width: _focus
                                      ? 132
                                      : math.min(
                                          c.maxWidth >= 1000 ? 440 : 420,
                                          c.maxWidth * 0.42,
                                        ),
                                  child: _focus
                                      ? _strip(vertical: true)
                                      : _studio(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      _topBar(),
                      Expanded(child: canvas),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: _focus
                            ? _strip()
                            : SizedBox(
                                // tablette tuvale daha çok yer
                                height:
                                    c.maxHeight *
                                    (MediaQuery.sizeOf(context).shortestSide >=
                                            600
                                        ? 0.38
                                        : 0.55),
                                child: _studio(),
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
            if (_tour)
              Positioned.fill(
                child: CoachMarks(
                  steps: _tourSteps(),
                  onDone: () {
                    setState(() => _tour = false);
                    widget.store.markTourSeen();
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<CoachStep> _tourSteps() => [
    CoachStep(
      _kTubes,
      'Renk al',
      'Bir tüpe dokun: fırçan o renge batar ve palete taze boya sıkılır.',
      icon: Icons.colorize_rounded,
    ),
    CoachStep(
      _kPalette,
      'Palette karıştır',
      'Renkleri palette üst üste sür, gerçek boya gibi karışsın: mavi + sarı = yeşil. '
          'Karışımın üstünden geçince fırçan o rengi alır. Su kabına dokunursan boya incelir.',
      icon: Icons.palette_outlined,
    ),
    CoachStep(
      _kCanvas,
      'Tuvale boya',
      'Parmağınla ya da kalemle tuvale sür. İki parmakla yakınlaşıp kaydırabilirsin. '
          'Bir yere basılı tutarsan oradaki renk fırçana alınır.',
      icon: Icons.brush_rounded,
    ),
    CoachStep(
      _kSide,
      'Temizle ve boyut seç',
      'Bez fırçanı siler, sünger paleti temizler. Kaydırıcıyla fırça boyutunu ayarla; '
          'aşağıdaki daire fırçandaki rengi ve boya miktarını gösterir.',
      icon: Icons.cleaning_services_outlined,
    ),
    CoachStep(
      _kTools,
      'Aletini seç',
      'Yuvarlak ve yassı fırça boyar, bıçak kalın boya sürer ya da kazır, parmak boyayı dağıtır. '
          'Resmin kendiliğinden kaydedilir.',
      icon: Icons.handyman_outlined,
    ),
  ];

  Widget _topBar() {
    Widget btn(IconData icon, String tip, VoidCallback? onTap) => Padding(
      padding: const EdgeInsets.only(left: 6),
      child: IconButton.filled(
        tooltip: tip,
        onPressed: onTap,
        style: IconButton.styleFrom(
          backgroundColor: Wood.cream,
          foregroundColor: Wood.mid,
          disabledBackgroundColor: Wood.cream.withValues(alpha: 0.25),
          disabledForegroundColor: Wood.mid,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: Icon(icon, size: 22),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Galeri',
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Wood.cream,
            ),
          ),
          // logo: EMU işareti + "Paint"
          Semantics(
            label: 'EmuPaint',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Image.asset(
                  'assets/brand/mark.png',
                  height: 24,
                  filterQuality: FilterQuality.medium,
                ),
                const SizedBox(width: 6),
                const Padding(
                  padding: EdgeInsets.only(bottom: 1),
                  child: Text(
                    'Paint',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      height: 1,
                      color: Wood.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          btn(
            Icons.undo_rounded,
            'Geri al',
            canvasSurface.canUndo
                ? () {
                    canvasSurface.undo();
                    _scheduleSave();
                    setState(() {});
                  }
                : null,
          ),
          btn(
            Icons.redo_rounded,
            'İleri al',
            canvasSurface.canRedo
                ? () {
                    canvasSurface.redo();
                    _scheduleSave();
                    setState(() {});
                  }
                : null,
          ),
          btn(Icons.more_horiz_rounded, 'Kaydet, paylaş, yardım', _exportSheet),
        ],
      ),
    );
  }

  Widget _easel() {
    const pad = 6.0, ledge = 8.0;
    return LayoutBuilder(
      builder: (context, c) {
        // tuvali biçimine göre mevcut alana sığdır
        final aw = c.maxWidth - 20 - pad * 2;
        final ah = c.maxHeight - 8 - pad * 2 - ledge;
        var w = aw, h = aw / widget.format.aspect;
        if (h > ah) {
          h = ah;
          w = ah * widget.format.aspect;
        }
        if (w < 40 || h < 40) return const SizedBox();
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(pad),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFA8743F), Color(0xFF8A5A2C)],
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black54,
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: SizedBox(
                  width: w,
                  height: h,

                  child: _loading
                      ? const ColoredBox(
                          color: Color(0xFFF2EEE4),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: Wood.accent,
                            ),
                          ),
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            SurfaceView(
                              surface: canvasSurface,
                              brush: brush,
                              zoomable: true,
                              onPick: _picked,
                              onStrokeStart: canvasSurface.pushUndo,
                              onStrokeEnd: () {
                                _scheduleSave();
                                setState(() {});
                              },
                            ),
                            // odak modu düğmesi
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: _FocusButton(
                                focus: _focus,
                                onTap: () => _setFocus(!_focus),
                              ),
                            ),
                            // boyut seçilirken fırçanın gerçek izini göster
                            IgnorePointer(
                              child: Center(
                                child: AnimatedOpacity(
                                  opacity: _sizing ? 1 : 0,
                                  duration: const Duration(milliseconds: 150),
                                  child: Container(
                                    width: brush.size * 2,
                                    height: brush.size * 2,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: _brushColor.withValues(
                                        alpha: brush.load > 0.02 ? 0.55 : 0,
                                      ),
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black38,
                                          blurRadius: 6,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              Container(
                width: w + pad * 2,
                height: ledge,
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(5),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFB07A43), Color(0xFF7C4F26)],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Fırça boyutu kaydırıcısı (dikey ya da yatay).
  Widget _sizeSlider({bool vertical = true}) {
    final slider = SliderTheme(
      data: SliderTheme.of(context).copyWith(
        activeTrackColor: Wood.accent,
        inactiveTrackColor: Colors.black38,
        thumbColor: Wood.cream,
        overlayColor: Wood.accent.withValues(alpha: 0.2),
        trackHeight: vertical ? 6 : 5,
      ),
      child: Slider(
        min: 3,
        max: 50,
        value: brush.size,
        onChangeStart: (_) => setState(() => _sizing = true),
        onChangeEnd: (_) => setState(() => _sizing = false),
        onChanged: (v) => setState(() => brush.size = v),
      ),
    );
    return vertical ? RotatedBox(quarterTurns: 3, child: slider) : slider;
  }

  Widget _studio() {
    return LayoutBuilder(
      builder: (context, c) => c.maxHeight > c.maxWidth * 1.4
          ? _studioTall(c)
          : _studioBody(compact: c.maxHeight < 440),
    );
  }

  /// Uzun ve dar panel (yatay iPad): palet üstte, kontroller altında yatay.
  Widget _studioTall(BoxConstraints c) {
    final paletteH = math.min((c.maxWidth - 28) / 0.92, c.maxHeight - 400);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF55301A), Color(0xFF3A1D0F)],
        ),
      ),
      child: Column(
        children: [
          _Handle(onDown: () => _setFocus(true), down: true),
          Row(
            key: _kTubes,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < tubes.length; i++)
                PaintTube(
                  color: tubes[i].color,
                  name: tubes[i].name,
                  selected: _lastTube == i,
                  onTap: () => _pickTube(i),
                ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: paletteH,
            child: KeyedSubtree(key: _kPalette, child: _palette()),
          ),
          const SizedBox(height: 18),
          Row(
            key: _kSide,
            children: [
              Tooltip(
                message: 'Fırçayı sil',
                child: GestureDetector(
                  onTap: _wipe,
                  child: SizedBox(
                    width: 64,
                    child: AnimatedRotation(
                      turns: _ragAnim ? -0.01 : -0.03,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.elasticOut,
                      child: const RagWidget(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Tooltip(
                message: 'Paleti temizle',
                child: GestureDetector(
                  onTap: _clearPalette,
                  child: const SizedBox(width: 64, child: Sponge()),
                ),
              ),
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: _sizeSlider(vertical: false),
                ),
              ),
              ListenableBuilder(
                listenable: Listenable.merge([canvasSurface, ?palette]),
                builder: (_, _) => BrushPreview(
                  color: _brushColor,
                  load: brush.load,
                  size: brush.size,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          // son karışımlar: palette yaptığın renklere tek dokunuşla dön
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Son karışımlar',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Wood.cream.withValues(alpha: 0.75),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: _recent.isEmpty
                ? Text(
                    'Palette renkleri karıştırınca burada görünür.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Wood.cream.withValues(alpha: 0.45),
                    ),
                  )
                : Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final m in _recent)
                        _Swatch(
                          color: _rgb(m),
                          ring: true,
                          onTap: () {
                            brush.loadPaint(m);
                            HapticFeedback.selectionClick();
                            setState(() => _lastTube = null);
                          },
                        ),
                    ],
                  ),
          ),
          const Spacer(),
          KeyedSubtree(key: _kTools, child: _tools()),
        ],
      ),
    );
  }

  Widget _studioBody({required bool compact}) {
    return Container(
      alignment: Alignment.topCenter,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF55301A), Color(0xFF3A1D0F)],
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          children: [
            _Handle(onDown: () => _setFocus(true), down: true),
            Row(
              key: _kTubes,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < tubes.length; i++)
                  PaintTube(
                    color: tubes[i].color,
                    name: tubes[i].name,
                    selected: _lastTube == i,
                    onTap: () => _pickTube(i),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: KeyedSubtree(key: _kPalette, child: _palette()),
                  ),
                  const SizedBox(width: 10),
                  KeyedSubtree(
                    key: _kSide,
                    child: _side(compact: compact),
                  ),
                ],
              ),
            ),
            // alçak ekranda (telefon yatay) boyut kaydırıcısı yatay durur
            if (compact)
              Row(
                children: [
                  const Icon(Icons.circle, size: 8, color: Wood.cream),
                  Expanded(
                    child: SizedBox(
                      height: 32,
                      child: _sizeSlider(vertical: false),
                    ),
                  ),
                  const Icon(Icons.circle, size: 18, color: Wood.cream),
                ],
              )
            else
              const SizedBox(height: 10),
            KeyedSubtree(key: _kTools, child: _tools()),
          ],
        ),
      ),
    );
  }

  /// Odak modunda tuvalin altında (yatayda yanında) kalan ince şerit.
  Widget _strip({bool vertical = false}) {
    final swatches = <Widget>[
      for (final c in _recent)
        _Swatch(
          color: _rgb(c),
          ring: true,
          onTap: () {
            brush.loadPaint(c);
            HapticFeedback.selectionClick();
            setState(() => _lastTube = null);
          },
        ),
      for (var i = 0; i < tubes.length; i++)
        _Swatch(
          color: tubes[i].color,
          selected: _lastTube == i,
          onTap: () {
            brush.loadPaint(tubes[i].absorbance);
            HapticFeedback.selectionClick();
            setState(() => _lastTube = i);
          },
        ),
    ];
    final preview = ListenableBuilder(
      listenable: canvasSurface,
      builder: (_, _) => GestureDetector(
        onTap: _wipe,
        child: BrushPreview(
          color: _brushColor,
          load: brush.load,
          size: brush.size,
        ),
      ),
    );
    final slider = SliderTheme(
      data: SliderTheme.of(context).copyWith(
        activeTrackColor: Wood.accent,
        inactiveTrackColor: Colors.black38,
        thumbColor: Wood.cream,
        overlayColor: Wood.accent.withValues(alpha: 0.2),
        trackHeight: 5,
      ),
      child: Slider(
        min: 3,
        max: 50,
        value: brush.size,
        onChangeStart: (_) => setState(() => _sizing = true),
        onChangeEnd: (_) => setState(() => _sizing = false),
        onChanged: (v) => setState(() => brush.size = v),
      ),
    );
    final deco = BoxDecoration(
      borderRadius: vertical
          ? const BorderRadius.horizontal(left: Radius.circular(18))
          : const BorderRadius.vertical(top: Radius.circular(18)),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF55301A), Color(0xFF3A1D0F)],
      ),
    );
    if (vertical) {
      return Container(
        decoration: deco,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        child: Column(
          children: [
            _Handle(onDown: () => _setFocus(false), down: false),
            preview,
            const SizedBox(height: 6),
            Flexible(
              flex: 2,
              child: GridView.count(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                crossAxisCount: 3,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                children: swatches,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              flex: 3,
              child: RotatedBox(quarterTurns: 3, child: slider),
            ),
            for (final row in [
              [Tool.round, Tool.flat],
              [Tool.knife, Tool.finger],
            ])
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final t in row)
                    _MiniTool(
                      tool: t,
                      selected: brush.tool == t,
                      onTap: () => setState(() => brush.tool = t),
                    ),
                ],
              ),
          ],
        ),
      );
    }
    return GestureDetector(
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) < -100) _setFocus(false);
      },
      child: Container(
        decoration: deco,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Handle(onDown: () => _setFocus(false), down: false),
            Row(
              children: [
                preview,
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: swatches.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => swatches[i],
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 34, child: slider),
            _tools(),
          ],
        ),
      ),
    );
  }

  Widget _palette() {
    return LayoutBuilder(
      builder: (context, c) {
        // palet çok uzun/dar olmasın (tablet): oranı 0.9–1.7 arasında tut
        var bw = c.maxWidth, bh = c.maxHeight;
        if (bh > bw / 0.9) bh = bw / 0.9;
        if (bw > bh * 1.7) bw = bh * 1.7;
        if (bw < 40 || bh < 40) return const SizedBox();
        final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
        final pw = (bw * dpr).round(), ph = (bh * dpr).round();
        final p = palette;
        if (p == null || (p.w - pw).abs() > 8 || (p.h - ph).abs() > 8) {
          final np = PaintSurface(pw, ph, kind: SurfaceKind.wood);
          // başlangıçta tüm renkler palette hazır dursun
          for (var i = 0; i < tubes.length; i++) {
            _squeeze(np, i);
          }
          np.commit();
          np.dirty = false;
          palette = np;
          if (widget.artworkId != null) {
            widget.store.loadPalette(id, np);
          }
        }
        return Center(
          child: SizedBox(
            width: bw,
            height: bh,
            child: Container(
              key: const Key('palette'),
              decoration: const ShapeDecoration(
                shape: PaletteShape(),
                shadows: [
                  BoxShadow(
                    color: Colors.black54,
                    blurRadius: 16,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipPath(
                      clipper: const ShapeBorderClipper(shape: PaletteShape()),
                      child: CustomPaint(
                        foregroundPainter: const PaletteBevelPainter(),
                        child: SurfaceView(
                          surface: palette!,
                          brush: brush,
                          onPick: _picked,
                          onStrokeStart: () => palette!.dirty = true,
                          onStrokeEnd: () {
                            _remember();
                            _scheduleSave();
                            setState(() {});
                          },
                        ),
                      ),
                    ),
                  ),
                  // paletin sağ altında duran su kabı
                  Builder(
                    builder: (_) {
                      final d = math.min(bw * 0.30, bh * 0.36);
                      return Positioned(
                        left: bw * 0.78 - d / 2,
                        top: bh * 0.70 - d / 2,
                        width: d,
                        height: d,
                        child: WaterCup(
                          tint: _waterTint,
                          dips: _dips,
                          onDip: _dip,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _side({bool compact = false}) {
    return SizedBox(
      width: 64,
      child: Column(
        children: [
          Tooltip(
            message: 'Fırçayı sil',
            child: GestureDetector(
              onTap: _wipe,
              child: AnimatedRotation(
                turns: _ragAnim ? -0.01 : -0.03,
                duration: const Duration(milliseconds: 300),
                curve: Curves.elasticOut,
                child: const RagWidget(),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Tooltip(
            message: 'Paleti temizle',
            child: Semantics(
              button: true,
              label: 'Paleti süngerle temizle',
              child: GestureDetector(
                onTap: _clearPalette,
                child: const Sponge(),
              ),
            ),
          ),
          if (compact) const Spacer() else Expanded(child: _sizeSlider()),
          // fırça boyayı aldıkça/harcadıkça anlık güncellenir
          ListenableBuilder(
            listenable: Listenable.merge([canvasSurface, ?palette]),
            builder: (_, _) => BrushPreview(
              color: _brushColor,
              load: brush.load,
              size: brush.size,
            ),
          ),
        ],
      ),
    );
  }

  /// Yüzen, buzlu cam görünümlü alet çubuğu.
  Widget _tools() {
    const names = {
      Tool.round: 'Yuvarlak fırça',
      Tool.flat: 'Yassı fırça',
      Tool.knife: 'Boya bıçağı',
      Tool.finger: 'Parmak',
    };
    const shortNames = {
      Tool.round: 'Yuvarlak',
      Tool.flat: 'Yassı',
      Tool.knife: 'Bıçak',
      Tool.finger: 'Parmak',
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          height: 56,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: 0.10),
                Colors.black.withValues(alpha: 0.30),
              ],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          ),
          child: Row(
            children: [
              for (final t in Tool.values)
                Expanded(
                  child: Tooltip(
                    message: names[t]!,
                    child: Semantics(
                      button: true,
                      selected: brush.tool == t,
                      label: names[t],
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => brush.tool = t);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            color: brush.tool == t
                                ? Colors.white.withValues(alpha: 0.16)
                                : Colors.transparent,
                            border: Border.all(
                              color: brush.tool == t
                                  ? Colors.white.withValues(alpha: 0.22)
                                  : Colors.transparent,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ToolIcon(
                                t,
                                size: 22,
                                color: brush.tool == t
                                    ? Colors.white
                                    : const Color(0xFFD9CFC5),
                              ),
                              const SizedBox(height: 2),
                              // yazı tipi: iPhone'da Apple'ın, Android'de Android'in sistem yazı tipi
                              Text(
                                shortNames[t]!,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  height: 1.1,
                                  fontWeight: brush.tool == t
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: brush.tool == t
                                      ? Colors.white
                                      : const Color(0xFFD9CFC5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tuvalin köşesindeki odak modu düğmesi.
class _FocusButton extends StatelessWidget {
  const _FocusButton({required this.focus, required this.onTap});
  final bool focus;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: focus ? 'Paleti göster' : 'Odak modu',
      child: Semantics(
        button: true,
        label: focus ? 'Paleti göster' : 'Odak modu: tuvali büyüt',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.38),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white24),
            ),
            child: Icon(
              focus
                  ? Icons.close_fullscreen_rounded
                  : Icons.open_in_full_rounded,
              size: 18,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

/// Paneli açıp kapatan tutamaç (dokun ya da kaydır).
class _Handle extends StatelessWidget {
  const _Handle({required this.onDown, required this.down});
  final VoidCallback onDown;
  final bool down; // true: aşağı kaydırınca kapanır
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: down ? 'Paleti gizle' : 'Paleti göster',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onDown,
        onVerticalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (down ? v > 100 : v < -100) onDown();
        },
        child: SizedBox(
          height: 18,
          width: double.infinity,
          child: Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Şeritteki yuvarlak renk.
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.onTap,
    this.selected = false,
    this.ring = false,
  });
  final Color color;
  final VoidCallback onTap;
  final bool selected, ring;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(
            color: selected
                ? Wood.accent
                : ring
                ? Colors.white70
                : Colors.black45,
            width: selected ? 3 : (ring ? 2 : 1),
          ),
          gradient: RadialGradient(
            center: const Alignment(-0.4, -0.5),
            colors: [Color.lerp(color, Colors.white, 0.35)!, color],
          ),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 3)],
        ),
      ),
    );
  }
}

class _MiniTool extends StatelessWidget {
  const _MiniTool({
    required this.tool,
    required this.selected,
    required this.onTap,
  });
  final Tool tool;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: selected ? Colors.white.withValues(alpha: 0.16) : null,
        ),
        child: ToolIcon(
          tool,
          size: 22,
          color: selected ? Colors.white : const Color(0xFFD9CFC5),
        ),
      ),
    );
  }
}
