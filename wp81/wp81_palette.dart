import 'package:flutter/material.dart';

/// Named WP8.1 accent color entry.
class WP81Accent {
  final String name;
  final Color color;
  const WP81Accent(this.name, this.color);
}

/// The resolved Windows Phone 8.1 colour scheme.
///
/// WP8.1 has two independent knobs, both live user settings:
///  - an **accent**, one of twenty fixed colours, used for tiles, headers and controls;
///  - a **background**, either Dark (black) or Light (white), which flips all chrome.
class WP81Palette {
  final Color accent;
  final Color background;
  final Color foreground;
  final Color foregroundSubtle;
  final Color inactive;
  final Color chrome;
  final Color onChrome;
  final bool isDark;

  const WP81Palette({
    required this.accent,
    required this.background,
    required this.foreground,
    required this.foregroundSubtle,
    required this.inactive,
    required this.chrome,
    required this.onChrome,
    required this.isDark,
  });

  static const Color darkChrome = Color(0xFF1F1F1F);
  static const Color lightChrome = Color(0xFFDDDDDD);
  static const Color borderOnWhite = Color(0xFF828282);
  static const Color hintOnWhite = Color(0x8C000000);

  static const Color defaultAccent = Color(0xFF6D8764); // Olive

  /// The twenty accent colours Windows Phone 8.1 offered.
  static const List<WP81Accent> accents = [
    WP81Accent('Lime', Color(0xFFA4C400)),
    WP81Accent('Green', Color(0xFF60A917)),
    WP81Accent('Emerald', Color(0xFF008A00)),
    WP81Accent('Teal', Color(0xFF00ABA9)),
    WP81Accent('Cyan', Color(0xFF1BA1E2)),
    WP81Accent('Cobalt', Color(0xFF0050EF)),
    WP81Accent('Indigo', Color(0xFF6A00FF)),
    WP81Accent('Violet', Color(0xFFAA00FF)),
    WP81Accent('Pink', Color(0xFFF472D0)),
    WP81Accent('Magenta', Color(0xFFD80073)),
    WP81Accent('Crimson', Color(0xFFA20025)),
    WP81Accent('Red', Color(0xFFE51400)),
    WP81Accent('Orange', Color(0xFFFA6800)),
    WP81Accent('Amber', Color(0xFFF0A30A)),
    WP81Accent('Yellow', Color(0xFFE3C800)),
    WP81Accent('Brown', Color(0xFF825A2C)),
    WP81Accent('Olive', Color(0xFF6D8764)),
    WP81Accent('Steel', Color(0xFF647687)),
    WP81Accent('Mauve', Color(0xFF76608A)),
    WP81Accent('Taupe', Color(0xFF87794E)),
  ];

  Color get onAccent => Colors.white;

  /// Half a turn round the colour wheel from [accent], with floored S & V.
  Color get accentOpposite => opposite(accent);

  static Color opposite(Color color) {
    final hsv = HSVColor.fromColor(color);
    return HSVColor.fromAHSV(
      1.0,
      (hsv.hue + 180.0) % 360.0,
      hsv.saturation < 0.65 ? 0.65 : hsv.saturation,
      hsv.value < 0.95 ? 0.95 : hsv.value,
    ).toColor();
  }

  factory WP81Palette.of(Color accent, bool isDark) {
    if (isDark) {
      return WP81Palette(
        accent: accent,
        background: Colors.black,
        foreground: Colors.white,
        foregroundSubtle: const Color(0x99FFFFFF),
        inactive: const Color(0x33FFFFFF),
        chrome: darkChrome,
        onChrome: Colors.white,
        isDark: true,
      );
    } else {
      return WP81Palette(
        accent: accent,
        background: Colors.white,
        foreground: Colors.black,
        foregroundSubtle: const Color(0x99000000),
        inactive: const Color(0x26000000),
        chrome: lightChrome,
        onChrome: Colors.black,
        isDark: false,
      );
    }
  }

  /// WP8.1's TextBox decoration: always white fill with a 2dp grey border.
  InputDecoration fieldDecoration({String? hintText, Widget? suffixIcon}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: hintOnWhite, fontFamily: 'SegoeUI'),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      suffixIcon: suffixIcon,
      enabledBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: borderOnWhite, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: accent, width: 2),
      ),
    );
  }
}

/// Provides the live [WP81Palette] down the widget tree so cached built-in
/// app instances update immediately when the user changes accent or theme.
class WP81PaletteScope extends InheritedWidget {
  final WP81Palette palette;

  const WP81PaletteScope({
    super.key,
    required this.palette,
    required super.child,
  });

  static WP81Palette? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<WP81PaletteScope>()
        ?.palette;
  }

  @override
  bool updateShouldNotify(WP81PaletteScope oldWidget) =>
      palette.accent != oldWidget.palette.accent ||
      palette.isDark != oldWidget.palette.isDark;
}
