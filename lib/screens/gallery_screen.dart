import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/artwork_store.dart';
import '../widgets/studio_widgets.dart';
import 'studio_screen.dart';

/// Ana ekran: kaydedilmiş resimler.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key, required this.store});
  final ArtworkStore store;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  late Future<List<Artwork>> _items = widget.store.list();

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.store.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() => _items = widget.store.list());
  }

  /// Yeni resim: önce tuval şeklini seç.
  Future<void> _new() async {
    final f = await showModalBottomSheet<CanvasFormat>(
      context: context,
      showDragHandle: true,
      backgroundColor: const Color(0xFF3A1D0F),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Tuval seç',
                style: Theme.of(c).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (final f in CanvasFormat.all)
                    Expanded(child: _formatTile(f, () => Navigator.pop(c, f))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (f != null) await _open(format: f);
  }

  Widget _formatTile(CanvasFormat f, VoidCallback onTap) {
    const box = 86.0;
    final w = f.aspect >= 1 ? box : box * f.aspect;
    final h = f.aspect >= 1 ? box / f.aspect : box;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            SizedBox(
              height: box,
              child: Center(
                child: Container(
                  width: w,
                  height: h,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2EEE4),
                    border: Border.all(color: Wood.frame, width: 4),
                    borderRadius: BorderRadius.circular(3),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black45,
                        blurRadius: 8,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              f.name,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '${f.w}×${f.h}',
              style: TextStyle(
                color: Wood.cream.withValues(alpha: 0.6),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _open({
    Artwork? artwork,
    CanvasFormat format = CanvasFormat.portrait,
  }) async {
    await Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (_, _, _) => StudioScreen(
          store: widget.store,
          artworkId: artwork?.id,
          format: artwork?.format ?? format,
        ),
        transitionsBuilder: (_, anim, _, child) => FadeTransition(
          opacity: anim,
          child: ScaleTransition(
            scale: Tween(
              begin: 0.96,
              end: 1.0,
            ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
            child: child,
          ),
        ),
      ),
    );
    // çıkışta kaydedilen resmi gör
    imageCache.clear();
    _refresh();
  }

  Future<void> _options(Artwork a) async {
    HapticFeedback.mediumImpact();
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: const Color(0xFF3A1D0F),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Kopyasını oluştur'),
              onTap: () => Navigator.pop(c, 'dup'),
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: Color(0xFFFF8A80),
              ),
              title: const Text(
                'Sil',
                style: TextStyle(color: Color(0xFFFF8A80)),
              ),
              onTap: () => Navigator.pop(c, 'del'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'dup') {
      await widget.store.duplicate(a.id);
    } else if (choice == 'del') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Resmi sil'),
          content: const Text('Bu resim kalıcı olarak silinecek.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Sil'),
            ),
          ],
        ),
      );
      if (ok == true) await widget.store.delete(a.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _new,
        backgroundColor: Wood.accent,
        foregroundColor: Wood.dark,
        icon: const Icon(Icons.brush_rounded),
        label: const Text(
          'Yeni resim',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            backgroundColor: Wood.dark,
            expandedHeight: 130,
            flexibleSpace: FlexibleSpaceBar(
              background: SafeArea(
                child: Padding(
                  padding: MediaQuery.sizeOf(context).shortestSide >= 600
                      ? const EdgeInsets.fromLTRB(16, 14, 16, 14)
                      : const EdgeInsets.fromLTRB(40, 14, 40, 14),
                  child: Image.asset(
                    // tablette logo sol üstte
                    alignment: MediaQuery.sizeOf(context).shortestSide >= 600
                        ? Alignment.centerLeft
                        : Alignment.center,
                    'assets/brand/wordmark.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    semanticLabel: 'EmuPaint',
                  ),
                ),
              ),
            ),
          ),
          FutureBuilder<List<Artwork>>(
            future: _items,
            builder: (context, snap) {
              final items = snap.data;
              if (items == null) {
                return const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (items.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: _empty(),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent:
                        MediaQuery.sizeOf(context).shortestSide >= 600
                        ? 330
                        : 260,
                    mainAxisSpacing: 18,
                    crossAxisSpacing: 16,
                    childAspectRatio: 0.92,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => _tile(items[i]),
                    childCount: items.length,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _empty() {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 120,
            height: 90,
            decoration: BoxDecoration(
              color: const Color(0xFFF2EEE4),
              border: Border.all(color: Wood.frame, width: 8),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Icon(
              Icons.palette_outlined,
              size: 40,
              color: Wood.frame,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Tuvalin seni bekliyor',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Wood.cream,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tüpten boya al, palette karıştır ve fırçayla tuvale sür.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFBFA98C)),
          ),
        ],
      ),
    );
  }

  Widget _tile(Artwork a) {
    final d = a.modified;
    final date =
        '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
    return GestureDetector(
      onTap: () => _open(artwork: a),
      onLongPress: () => _options(a),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            // dikey/kare resimler kırpılmadan, kendi oranında çerçevelenir
            child: Center(
              child: AspectRatio(
                aspectRatio: a.format.aspect,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFA8743F), Color(0xFF8A5A2C)],
                    ),
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black54,
                        blurRadius: 12,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Image.file(
                    a.thumb,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  date,
                  style: const TextStyle(
                    color: Color(0xFFBFA98C),
                    fontSize: 13,
                  ),
                ),
              ),
              InkResponse(
                onTap: () => _options(a),
                child: const Icon(
                  Icons.more_horiz_rounded,
                  color: Color(0xFFBFA98C),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
