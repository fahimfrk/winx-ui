import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'wp81/widgets/metro_scroll_behavior.dart';
import 'wp81/wp81_palette.dart';
import 'wp81/wp81_settings.dart';
import 'wp81/wp81_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GestureBinding.instance.resamplingEnabled = true;
  PaintingBinding.instance.imageCache.maximumSize = 500;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 150 << 20;
  final settings = WP81Settings();
  await settings.init();
  runApp(MetroWin10LauncherApp(settings: settings));
}

class MetroWin10LauncherApp extends StatelessWidget {
  final WP81Settings settings;
  const MetroWin10LauncherApp({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        final palette = settings.palette;
        return MaterialApp(
          title: 'winxui',
          debugShowCheckedModeBanner: false,
          scrollBehavior: const MetroScrollBehavior(),
          theme: ThemeData(
            fontFamily: 'SegoeUI',
            brightness: palette.isDark ? Brightness.dark : Brightness.light,
            scaffoldBackgroundColor: palette.background,
            colorScheme: ColorScheme.fromSeed(
              seedColor: palette.accent,
              brightness: palette.isDark ? Brightness.dark : Brightness.light,
            ),
          ),
          home: WP81PaletteScope(
            palette: palette,
            child: WP81Shell(settings: settings),
          ),
        );
      },
    );
  }
}
