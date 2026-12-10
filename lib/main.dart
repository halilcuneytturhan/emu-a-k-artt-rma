import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'engine/brush.dart';
import 'engine/paint_surface.dart';
import 'widgets/studio_widgets.dart';
import 'widgets/surface_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const EmuPaintApp());
}

class EmuPaintApp extends StatelessWidget {
  const EmuPaintApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EmuPaint',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Wood.accent, brightness: Brightness.dark),
        scaffoldBackgroundColor: Wood.dark,
      ),
      home: const StudioScreen(),
    );
  }
}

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
  const StudioScreen({super.key});

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  final brush = Brush()..wipe();
  final canvasSurface = PaintSurface(720, 540, kind: SurfaceKind.linen);
  PaintSurface? palette;
  bool _ragAnim = false;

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
      // tüpten palete bir damla sık: paletin üst kenarı boyunca yay
      final t = i / (tubes.length - 1);
      final ang = math.pi * (1.08 + 0.84 * t);
      final x = p.w / 2 + math.cos(ang) * p.w * 0.40;
      final y = p.h * 0.56 + math.sin(ang) * p.h * 0.40;
      p.blob(x, y, p.w * 0.042, c);
      p.commit();
    }
    HapticFeedback.selectionClick();
    setState(() {});
  }

  void _wipe() {
    brush.wipe();
    HapticFeedback.lightImpact();
    setState(() => _ragAnim = !_ragAnim);
  }

  Future<void> _newCanvas() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Yeni tuval'),
        content: const Text('Tuval temizlensin mi? (Geri al ile dönebilirsin.)'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Temizle')),
        ],
      ),
    );
    if (ok == true) {
      canvasSurface.clear();
      setState(() {});
    }
  }

  Future<void> _save() async {
    final png = await canvasSurface.toPng();
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/emupaint_${DateTime.now().millisecondsSinceEpoch}.png');
    await f.writeAsBytes(png);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: 'EmuPaint ile yaptım'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _topBar(),
            _easel(),
            Expanded(child: _studio()),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    Widget chip(IconData icon, String tip, VoidCallback? onTap) => Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Material(
            color: Wood.cream,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Tooltip(
                message: tip,
                child: SizedBox(width: 40, height: 40, child: Icon(icon, color: Wood.mid, size: 22)),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 14, 8),
      child: Row(
        children: [
          const Text.rich(TextSpan(children: [
            TextSpan(text: 'Emu', style: TextStyle(color: Color(0xFFF1DCBC))),
            TextSpan(text: 'Paint', style: TextStyle(color: Wood.accent, fontWeight: FontWeight.w700)),
          ]), style: TextStyle(fontSize: 22)),
          const Spacer(),
          chip(Icons.undo_rounded, 'Geri al', () {
            canvasSurface.undo();
            setState(() {});
          }),
          chip(Icons.note_add_outlined, 'Yeni tuval', _newCanvas),
          chip(Icons.ios_share_rounded, 'Kaydet / paylaş', _save),
        ],
      ),
    );
  }

  Widget _easel() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFA8743F), Color(0xFF8A5A2C)],
              ),
              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 20, offset: Offset(0, 8))],
            ),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: SurfaceView(
                surface: canvasSurface,
                brush: brush,
                onStrokeStart: canvasSurface.pushUndo,
                onStrokeEnd: () => setState(() {}),
              ),
            ),
          ),
          Container(
            height: 14,
            margin: const EdgeInsets.symmetric(horizontal: 0),
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(6)),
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
  }

  Widget _studio() {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5B4130), Color(0xFF3D2B1F)],
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < tubes.length; i++)
                PaintTube(color: tubes[i].color, name: tubes[i].name, onTap: () => _pickTube(i)),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _palette()),
                const SizedBox(width: 10),
                _side(),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _tools(),
        ],
      ),
    );
  }

  Widget _palette() {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 40 || c.maxHeight < 40) return const SizedBox();
      final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
      palette ??= PaintSurface((c.maxWidth * dpr).round(), (c.maxHeight * dpr).round(),
          kind: SurfaceKind.wood);
      return Container(
        decoration: const ShapeDecoration(
          shape: _PaletteShape(),
          shadows: [BoxShadow(color: Colors.black54, blurRadius: 16, offset: Offset(0, 8))],
        ),
        child: ClipPath(
          clipper: const ShapeBorderClipper(shape: _PaletteShape()),
          child: SurfaceView(
            surface: palette!,
            brush: brush,
            onStrokeEnd: () => setState(() {}),
          ),
        ),
      );
    });
  }

  Widget _side() {
    return SizedBox(
      width: 64,
      child: Column(
        children: [
          GestureDetector(
            onTap: _wipe,
            child: AnimatedRotation(
              turns: _ragAnim ? -0.02 : -0.03,
              duration: const Duration(milliseconds: 250),
              curve: Curves.elasticOut,
              child: Container(
                width: 60,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFE9DFCF),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(10),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(8),
                  ),
                  boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 6, offset: Offset(0, 3))],
                ),
                child: const Text('Bez',
                    style: TextStyle(color: Color(0xFF6B5442), fontWeight: FontWeight.w600)),
              ),
            ),
          ),
          Expanded(
            child: RotatedBox(
              quarterTurns: 3,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: Wood.accent,
                  inactiveTrackColor: Colors.black38,
                  thumbColor: Wood.cream,
                  trackHeight: 6,
                ),
                child: Slider(
                  min: 3,
                  max: 50,
                  value: brush.size,
                  onChanged: (v) => setState(() => brush.size = v),
                ),
              ),
            ),
          ),
          BrushPreview(color: _brushColor, load: brush.load, size: brush.size),
        ],
      ),
    );
  }

  Widget _tools() {
    const names = {
      Tool.round: 'Yuvarlak',
      Tool.flat: 'Yassı',
      Tool.knife: 'Bıçak',
      Tool.finger: 'Parmak',
    };
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(22)),
      child: Row(
        children: [
          for (final t in Tool.values)
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => brush.tool = t),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: brush.tool == t ? Wood.cream : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      ToolIcon(t, color: brush.tool == t ? Wood.mid : const Color(0xFFE9D8BF)),
                      Text(names[t]!,
                          style: TextStyle(
                              fontSize: 11,
                              color: brush.tool == t ? Wood.mid : const Color(0xFFE9D8BF))),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Başparmak delikli, organik ressam paleti şekli.
class _PaletteShape extends ShapeBorder {
  const _PaletteShape();

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect r, {TextDirection? textDirection}) {
    final w = r.width, h = r.height;
    Offset p(double x, double y) => Offset(r.left + x * w, r.top + y * h);
    final outer = Path()
      ..moveTo(p(0.5, 0).dx, p(0.5, 0).dy)
      ..cubicTo(p(0.85, 0).dx, p(0.85, 0).dy, p(1, 0.22).dx, p(1, 0.22).dy, p(1, 0.5).dx, p(1, 0.5).dy)
      ..cubicTo(p(1, 0.85).dx, p(1, 0.85).dy, p(0.78, 1).dx, p(0.78, 1).dy, p(0.5, 1).dx, p(0.5, 1).dy)
      ..cubicTo(p(0.3, 1).dx, p(0.3, 1).dy, p(0.22, 0.86).dx, p(0.22, 0.86).dy, p(0.12, 0.88).dx,
          p(0.12, 0.88).dy)
      ..cubicTo(p(0.02, 0.9).dx, p(0.02, 0.9).dy, p(0, 0.7).dx, p(0, 0.7).dy, p(0, 0.5).dx, p(0, 0.5).dy)
      ..cubicTo(p(0, 0.2).dx, p(0, 0.2).dy, p(0.2, 0).dx, p(0.2, 0).dy, p(0.5, 0).dx, p(0.5, 0).dy)
      ..close();
    final hole = Path()..addOval(Rect.fromCenter(center: p(0.16, 0.66), width: 30, height: 38));
    return Path.combine(PathOperation.difference, outer, hole);
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}
