import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';

import 'data/artwork_store.dart';
import 'screens/gallery_screen.dart';
import 'widgets/studio_widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Telefonda dikey; tablette her yön serbest.
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  final shortest = view.physicalSize.shortestSide / view.devicePixelRatio;
  if (shortest < 600) {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Wood.dark,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(EmuPaintApp(store: ArtworkStore()));
}

class EmuPaintApp extends StatelessWidget {
  const EmuPaintApp({super.key, required this.store, this.home});
  final ArtworkStore store;

  /// Ana ekran yerine açılacak ekran (önizleme ve ekran görüntüleri için).
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: Wood.accent,
      brightness: Brightness.dark,
      surface: const Color(0xFF33241A),
      primary: Wood.accent,
    );
    return MaterialApp(
      title: 'EmuPaint',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Inter',
        colorScheme: scheme,
        scaffoldBackgroundColor: Wood.dark,
        dialogTheme: const DialogThemeData(backgroundColor: Color(0xFF3A1D0F)),
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: Color(0xFF3A1D0F),
          contentTextStyle: TextStyle(color: Wood.cream),
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: CupertinoPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          },
        ),
      ),
      home: home ?? GalleryScreen(store: store),
    );
  }
}
