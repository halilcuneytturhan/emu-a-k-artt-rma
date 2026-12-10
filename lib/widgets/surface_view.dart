import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../engine/brush.dart';
import '../engine/paint_surface.dart';

/// Bir boya yüzeyini gösterir ve dokunuşları fırça vuruşuna çevirir.
class SurfaceView extends StatefulWidget {
  const SurfaceView({
    super.key,
    required this.surface,
    required this.brush,
    this.onStrokeStart,
    this.onStrokeEnd,
  });

  final PaintSurface surface;
  final Brush brush;
  final VoidCallback? onStrokeStart;
  final VoidCallback? onStrokeEnd;

  @override
  State<SurfaceView> createState() => _SurfaceViewState();
}

class _SurfaceViewState extends State<SurfaceView> {
  Stroke? _stroke;
  int? _pointer;
  bool _moved = false;

  (double, double, double) _map(PointerEvent e, Size size) {
    final s = widget.surface;
    final sx = s.w / size.width, sy = s.h / size.height;
    var r = widget.brush.size * sx;
    if (e.kind == PointerDeviceKind.stylus && e.pressureMax > e.pressureMin) {
      final p = (e.pressure - e.pressureMin) / (e.pressureMax - e.pressureMin);
      r *= 0.35 + p * 0.9;
    }
    return (e.localPosition.dx * sx, e.localPosition.dy * sy, r);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (_pointer != null) return; // tek parmak
          _pointer = e.pointer;
          _moved = false;
          widget.onStrokeStart?.call();
          final (x, y, r) = _map(e, size);
          _stroke = Stroke(widget.surface, widget.brush, x, y, r);
        },
        onPointerMove: (e) {
          if (e.pointer != _pointer) return;
          final (x, y, r) = _map(e, size);
          _stroke!.r = r;
          _stroke!.moveTo(x, y);
          _moved = true;
        },
        onPointerUp: (e) {
          if (e.pointer != _pointer) return;
          if (!_moved) _stroke?.tap();
          _stroke = null;
          _pointer = null;
          widget.onStrokeEnd?.call();
        },
        onPointerCancel: (e) {
          if (e.pointer != _pointer) return;
          _stroke = null;
          _pointer = null;
          widget.onStrokeEnd?.call();
        },
        child: CustomPaint(
          size: size,
          painter: _SurfacePainter(widget.surface),
        ),
      );
    });
  }
}

class _SurfacePainter extends CustomPainter {
  _SurfacePainter(this.surface) : super(repaint: surface);
  final PaintSurface surface;

  @override
  void paint(Canvas canvas, Size size) {
    final img = surface.image;
    if (img == null) return;
    paintImage(
      canvas: canvas,
      rect: Offset.zero & size,
      image: img,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_SurfacePainter old) => old.surface != surface;
}
