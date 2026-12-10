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

  Future<void> _open([String? id]) async {
    await Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (_, _, _) =>
            StudioScreen(store: widget.store, artworkId: id),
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
        onPressed: () => _open(),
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
            expandedHeight: 220,
            flexibleSpace: FlexibleSpaceBar(
              background: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.9,
                    colors: [Color(0xFF4A1C06), Wood.dark],
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(40, 8, 40, 30),
                    // logonun kare zemini, başlığın zeminine yumuşakça karışsın
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (r) => const RadialGradient(
                        radius: 0.5,
                        colors: [Colors.white, Colors.white, Colors.transparent],
                        stops: [0, 0.7, 1],
                      ).createShader(r),
                      child: Image.asset('assets/brand/logo.png', fit: BoxFit.contain),
                    ),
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
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 260,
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
      onTap: () => _open(a.id),
      onLongPress: () => _options(a),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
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
