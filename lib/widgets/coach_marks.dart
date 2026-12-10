import 'package:flutter/material.dart';

import 'studio_widgets.dart';

/// Tanıtım adımı: ekranda vurgulanacak bölüm ve açıklaması.
class CoachStep {
  const CoachStep(this.target, this.title, this.text, {this.icon});
  final GlobalKey target;
  final String title;
  final String text;
  final IconData? icon;
}

/// Ekranı karartıp her adımda bir bölümü aydınlatan tanıtım katmanı.
class CoachMarks extends StatefulWidget {
  const CoachMarks({super.key, required this.steps, required this.onDone});
  final List<CoachStep> steps;
  final VoidCallback onDone;

  @override
  State<CoachMarks> createState() => _CoachMarksState();
}

class _CoachMarksState extends State<CoachMarks> {
  int _i = 0;

  Rect? _rectOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    final me = context.findRenderObject() as RenderBox?;
    if (box == null || me == null || !box.hasSize) return null;
    final tl = box.localToGlobal(Offset.zero, ancestor: me);
    return (tl & box.size).inflate(8);
  }

  void _next() {
    if (_i < widget.steps.length - 1) {
      setState(() => _i++);
    } else {
      widget.onDone();
    }
  }

  @override
  void initState() {
    super.initState();
    // hedeflerin konumu ilk çizimden sonra belli olur
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        final step = widget.steps[_i];
        final hole =
            _rectOf(step.target) ??
            Rect.fromCenter(
              center: size.center(Offset.zero),
              width: 0,
              height: 0,
            );
        final last = _i == widget.steps.length - 1;
        // açıklama kutusu: vurgulanan bölümün altında ya da üstünde, hangisinde yer varsa
        final below = size.height - hole.bottom > hole.top;
        const cardH = 190.0;
        final cardTop = below
            ? (hole.bottom + 14).clamp(16.0, size.height - cardH - 16)
            : (hole.top - cardH - 14).clamp(16.0, size.height - cardH - 16);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _next,
          child: Stack(
            children: [
              TweenAnimationBuilder<Rect?>(
                tween: RectTween(end: hole),
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutCubic,
                builder: (_, r, _) =>
                    CustomPaint(size: size, painter: _DimPainter(r ?? hole)),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutCubic,
                left: 20,
                right: 20,
                top: cardTop,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: _card(step, last, key: ValueKey(_i)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _card(CoachStep step, bool last, {Key? key}) {
    final theme = Theme.of(context);
    return Container(
      key: key,
      decoration: BoxDecoration(
        color: const Color(0xFF3A1D0F),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Wood.accent.withValues(alpha: 0.25)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (step.icon != null) ...[
                  Icon(step.icon, color: Wood.accent, size: 22),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    step.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${_i + 1}/${widget.steps.length}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: Wood.cream.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(width: 6),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              step.text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Wood.cream,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (!last)
                  TextButton(
                    onPressed: widget.onDone,
                    child: Text(
                      'Atla',
                      style: TextStyle(
                        color: Wood.cream.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                const Spacer(),
                FilledButton(
                  onPressed: _next,
                  style: FilledButton.styleFrom(
                    backgroundColor: Wood.accent,
                    foregroundColor: Wood.dark,
                  ),
                  child: Text(last ? 'Resme başla' : 'İleri'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DimPainter extends CustomPainter {
  _DimPainter(this.hole);
  final Rect hole;

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(hole, const Radius.circular(18));
    final path = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addRRect(rr),
    );
    canvas.drawPath(
      path,
      Paint()..color = Colors.black.withValues(alpha: 0.72),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Wood.accent.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.hole != hole;
}
