import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../wp81_palette.dart';

/// The three capacitive WP8.1 keys along the bottom: Back, Start, and Search.
class WP81NavBar extends StatelessWidget {
  static const double heightDp = 48.0;

  final WP81Palette palette;
  final bool accented;
  final bool searchOffered;
  final VoidCallback? onBack;
  final VoidCallback? onBackLongPress;
  final VoidCallback? onStart;
  final VoidCallback? onStartLongPress;
  final VoidCallback? onSearch;
  final VoidCallback? onSearchLongPress;

  const WP81NavBar({
    super.key,
    required this.palette,
    this.accented = false,
    this.searchOffered = false,
    this.onBack,
    this.onBackLongPress,
    this.onStart,
    this.onStartLongPress,
    this.onSearch,
    this.onSearchLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final bg = accented ? palette.accent : palette.background;
    final fg = accented ? palette.onAccent : palette.foreground;

    return Container(
      height: heightDp,
      color: bg,
      child: Row(
        children: [
          const Spacer(),
          _NavKey(
            svgAsset: 'assets/custom_icons_8/appbar.arrow.left.svg',
            color: fg,
            onTap: () {
              HapticFeedback.lightImpact();
              onBack?.call();
            },
            onLongPress: () {
              HapticFeedback.mediumImpact();
              onBackLongPress?.call();
            },
          ),
          const Spacer(),
          _NavKey(
            isWindowsKey: true,
            color: fg,
            onTap: () {
              HapticFeedback.lightImpact();
              onStart?.call();
            },
            onLongPress: () {
              HapticFeedback.mediumImpact();
              onStartLongPress?.call();
            },
          ),
          const Spacer(),
          _NavKey(
            svgAsset: 'assets/custom_icons_8/appbar.magnify.svg',
            color: searchOffered ? palette.accent : fg,
            onTap: () {
              HapticFeedback.lightImpact();
              onSearch?.call();
            },
            onLongPress: () {
              HapticFeedback.mediumImpact();
              onSearchLongPress?.call();
            },
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

class _NavKey extends StatelessWidget {
  final String? svgAsset;
  final bool isWindowsKey;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _NavKey({
    this.svgAsset,
    this.isWindowsKey = false,
    required this.color,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: SizedBox(
        width: 56,
        height: WP81NavBar.heightDp,
        child: Center(
          child: isWindowsKey
              ? CustomPaint(
                  size: const Size(18, 18),
                  painter: _WindowsLogoPainter(color),
                )
              : SvgPicture.asset(
                  svgAsset!,
                  width: 22,
                  height: 22,
                  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                ),
        ),
      ),
    );
  }
}

class _WindowsLogoPainter extends CustomPainter {
  final Color color;
  _WindowsLogoPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final w = size.width;
    final h = size.height;
    const gap = 1.8;

    // Perspective Windows 8/WP8.1 logo
    final path = Path()
      // Top-left
      ..moveTo(0, h * 0.14)
      ..lineTo(w * 0.44 - gap / 2, h * 0.08)
      ..lineTo(w * 0.44 - gap / 2, h * 0.5 - gap / 2)
      ..lineTo(0, h * 0.5 - gap / 2)
      ..close()
      // Top-right
      ..moveTo(w * 0.44 + gap / 2, h * 0.07)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.5 - gap / 2)
      ..lineTo(w * 0.44 + gap / 2, h * 0.5 - gap / 2)
      ..close()
      // Bottom-left
      ..moveTo(0, h * 0.5 + gap / 2)
      ..lineTo(w * 0.44 - gap / 2, h * 0.5 + gap / 2)
      ..lineTo(w * 0.44 - gap / 2, h * 0.92)
      ..lineTo(0, h * 0.86)
      ..close()
      // Bottom-right
      ..moveTo(w * 0.44 + gap / 2, h * 0.5 + gap / 2)
      ..lineTo(w, h * 0.5 + gap / 2)
      ..lineTo(w, h)
      ..lineTo(w * 0.44 + gap / 2, h * 0.93)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_WindowsLogoPainter oldDelegate) => oldDelegate.color != color;
}
