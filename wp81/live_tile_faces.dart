import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import '../models/app_info.dart';
import '../services/music_player_service.dart';
import 'widgets/metro_controls.dart';
import 'wp81_palette.dart';

/// Maps built-in system package names to bundled Metro SVG icons.
String systemSvgForPackage(String packageName) {
  switch (packageName) {
    case 'system.phone':
      return 'assets/custom_icons_8/appbar.phone.svg';
    case 'system.messaging':
      return 'assets/custom_icons_8/appbar.message.svg';
    case 'system.people':
      return 'assets/custom_icons_8/appbar.people.svg';
    case 'system.ie':
      return 'assets/custom_icons_8/appbar.ie.svg';
    case 'system.cortana':
      return 'assets/custom_icons_8/appbar.microphone.svg';
    case 'system.calendar':
      return 'assets/custom_icons_8/appbar.calendar.svg';
    case 'system.weather':
      return 'assets/custom_icons_8/appbar.weather.sun.svg';
    case 'system.zune':
      return 'assets/custom_icons_8/appbar.music.svg';
    case 'system.files':
      return 'assets/custom_icons_8/appbar.folder.svg';
    case 'system.news':
      return 'assets/custom_icons_8/appbar.newspaper.svg';
    case 'system.alarms':
      return 'assets/custom_icons_8/appbar.clock.svg';
    case 'system.notepad':
      return 'assets/custom_icons_8/appbar.book.open.svg';
    case 'system.calculator':
      return 'assets/custom_icons_8/appbar.calculator.svg';
    case 'system.battery':
      return 'assets/custom_icons_8/appbar.battery.2.svg';
    case 'system.minesweeper':
      return 'assets/custom_icons_8/appbar.flag.svg';
    case 'system.solitaire':
      return 'assets/custom_icons_8/appbar.cards.spade.svg';
    case 'system.settings':
      return 'assets/custom_icons_8/appbar.cog.svg';
    case 'system.welcome':
      return 'assets/custom_icons_8/appbar.information.circle.svg';
    default:
      return 'assets/custom_icons_8/appbar.app.svg';
  }
}

/// Shared live data snapshot passed down to Live Tiles.
class LiveTileData {
  final double? temperatureC;
  final String weatherCondition;
  final String weatherCity;
  final double? highC;
  final double? lowC;
  final String? headlineTitle;
  final String? headlineSource;
  final String? nextAlarm;
  final int batteryLevel;
  final bool isCharging;
  final String? nowPlayingTitle;
  final String? nowPlayingArtist;
  final bool nowPlayingActive;
  final Duration nowPlayingPosition;
  final Duration nowPlayingDuration;
  final String? nextTrackTitle;
  final String? nextTrackArtist;
  final List<ShadeEntry> notifications;
  final List<String> contactInitials;

  const LiveTileData({
    this.temperatureC,
    this.weatherCondition = 'Clear',
    this.weatherCity = 'Local',
    this.highC,
    this.lowC,
    this.headlineTitle,
    this.headlineSource,
    this.nextAlarm,
    this.batteryLevel = 86,
    this.isCharging = false,
    this.nowPlayingTitle,
    this.nowPlayingArtist,
    this.nowPlayingActive = false,
    this.nowPlayingPosition = Duration.zero,
    this.nowPlayingDuration = Duration.zero,
    this.nextTrackTitle,
    this.nextTrackArtist,
    this.notifications = const [],
    this.contactInitials = const ['AL', 'MJ', 'SK', 'DR', 'EP', 'TC', 'BN', 'KL', 'JW'],
  });
}

/// Renders the visual face of a WP8.1 Start tile.
class LiveTileFace extends StatefulWidget {
  final Tile tile;
  final WP81Palette palette;
  final LiveTileData liveData;
  final AppInfo? appInfo;
  final List<Tile> folderChildren;
  final bool transparentForWallpaper;
  final bool transparentBackground;
  final bool transparentBorder;
  final double transparentBorderBlur;
  final bool showCounts;
  final double dimOpacity;
  final double cornerRadius;
  final bool plainAppIcons;
  final bool useIconColors;
  final VoidCallback? onMediaPrev;
  final VoidCallback? onMediaPlayPause;
  final VoidCallback? onMediaNext;
  final ValueChanged<Duration>? onMediaSeek;

  const LiveTileFace({
    super.key,
    required this.tile,
    required this.palette,
    required this.liveData,
    this.appInfo,
    this.folderChildren = const [],
    this.transparentForWallpaper = false,
    this.transparentBackground = false,
    this.transparentBorder = false,
    this.transparentBorderBlur = 0.55,
    this.showCounts = true,
    this.dimOpacity = 0.0,
    this.cornerRadius = 0.0,
    this.plainAppIcons = false,
    this.useIconColors = false,
    this.onMediaPrev,
    this.onMediaPlayPause,
    this.onMediaNext,
    this.onMediaSeek,
  });

  @override
  State<LiveTileFace> createState() => _LiveTileFaceState();
}

class _SoftBorderPainter extends CustomPainter {
  final Color color;
  final double blurFactor;
  final double cornerRadius;

  const _SoftBorderPainter({
    required this.color,
    required this.blurFactor,
    this.cornerRadius = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Wide, soft, translucent edge glow + soft outer bloom (zero blur shader / saveLayer).
    final spreadPx = (10.0 + blurFactor * 18.0).clamp(2.0, size.shortestSide * 0.48);
    final glowAlpha = (0.04 + blurFactor * 0.14).clamp(0.0, 0.22);
    final rect = Offset.zero & size;

    final cStart = color.withValues(alpha: glowAlpha);
    final cMid = color.withValues(alpha: glowAlpha * 0.38);
    final cEnd = color.withValues(alpha: 0.0);
    const stops = [0.0, 0.45, 1.0];

    final edgePaint = Paint();

    // Top inward glow
    final topRect = Rect.fromLTWH(0, 0, size.width, spreadPx);
    edgePaint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [cStart, cMid, cEnd],
      stops: stops,
    ).createShader(topRect);
    canvas.drawRect(topRect, edgePaint);

    // Bottom inward glow
    final bottomRect = Rect.fromLTWH(0, size.height - spreadPx, size.width, spreadPx);
    edgePaint.shader = LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [cStart, cMid, cEnd],
      stops: stops,
    ).createShader(bottomRect);
    canvas.drawRect(bottomRect, edgePaint);

    // Left inward glow
    final leftRect = Rect.fromLTWH(0, 0, spreadPx, size.height);
    edgePaint.shader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [cStart, cMid, cEnd],
      stops: stops,
    ).createShader(leftRect);
    canvas.drawRect(leftRect, edgePaint);

    // Right inward glow
    final rightRect = Rect.fromLTWH(size.width - spreadPx, 0, spreadPx, size.height);
    edgePaint.shader = LinearGradient(
      begin: Alignment.centerRight,
      end: Alignment.centerLeft,
      colors: [cStart, cMid, cEnd],
      stops: stops,
    ).createShader(rightRect);
    canvas.drawRect(rightRect, edgePaint);

    // Thicker, softer outer bloom + translucent perimeter border
    final outerWidth = 5.0 + blurFactor * 6.0;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = color.withValues(alpha: glowAlpha * 0.35)
      ..strokeWidth = outerWidth;
    if (cornerRadius > 0) {
      final rrect = RRect.fromRectAndRadius(rect, Radius.circular(cornerRadius));
      canvas.drawRRect(rrect, strokePaint);
      final coreAlpha = (0.20 * (1.0 - blurFactor * 0.35)).clamp(0.06, 0.24);
      strokePaint
        ..color = color.withValues(alpha: coreAlpha)
        ..strokeWidth = 2.4 + blurFactor * 0.8;
      canvas.drawRRect(rrect, strokePaint);
    } else {
      canvas.drawRect(rect, strokePaint);

      final coreAlpha = (0.20 * (1.0 - blurFactor * 0.35)).clamp(0.06, 0.24);
      strokePaint
        ..color = color.withValues(alpha: coreAlpha)
        ..strokeWidth = 2.4 + blurFactor * 0.8;
      canvas.drawRect(rect, strokePaint);
    }
  }

  @override
  bool shouldRepaint(_SoftBorderPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.blurFactor != blurFactor ||
      oldDelegate.cornerRadius != cornerRadius;
}

class _LiveTileFaceState extends State<LiveTileFace> {
  static final Map<String, Color> _iconColorCache = {};
  static final Set<String> _extractingColors = {};

  static const Map<String, Color> _builtInTileColors = {
    'system.alarms': Color(0xFF1BA1E2),
    'system.files': Color(0xFF00ABA9),
    'system.zune': Color(0xFFD80073),
    'system.phone': Color(0xFF60A917),
    'system.messaging': Color(0xFF008A00),
    'system.people': Color(0xFFFA6800),
    'system.ie': Color(0xFF00AFF0),
    'system.cortana': Color(0xFF0050EF),
    'system.calendar': Color(0xFF6A00FF),
    'system.weather': Color(0xFF1BA1E2),
    'system.news': Color(0xFFA20025),
    'system.notepad': Color(0xFFF0A30A),
    'system.calculator': Color(0xFF647687),
    'system.battery': Color(0xFF008A00),
    'system.minesweeper': Color(0xFFE51400),
    'system.solitaire': Color(0xFF008A00),
    'system.settings': Color(0xFF647687),
    'system.welcome': Color(0xFFAA00FF),
  };

  int _flipTick = 0;
  Timer? _timer;
  double? _dragSeekMs;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted) setState(() => _flipTick++);
    });
    _ensureIconColor();
  }

  @override
  void didUpdateWidget(LiveTileFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.useIconColors &&
        (!oldWidget.useIconColors ||
            oldWidget.appInfo?.iconBytes != widget.appInfo?.iconBytes)) {
      _ensureIconColor();
    }
  }

  void _ensureIconColor() {
    if (!widget.useIconColors || widget.tile.customColor != null) return;
    final pkg = widget.tile.packageName;
    if (_iconColorCache.containsKey(pkg) || _extractingColors.contains(pkg)) {
      return;
    }
    final bytes = widget.appInfo?.iconBytes;
    if (bytes == null || bytes.isEmpty) return;
    _extractingColors.add(pkg);
    _extractDominantColor(bytes).then((color) {
      _extractingColors.remove(pkg);
      if (color != null) {
        _iconColorCache[pkg] = color;
        if (mounted) setState(() {});
      }
    });
  }

  static Future<Color?> _extractDominantColor(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 24,
        targetHeight: 24,
      );
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
      frame.image.dispose();
      codec.dispose();
      if (data == null) return null;

      final pixels = data.buffer.asUint8List();
      final buckets = <int, ({double weight, double r, double g, double b})>{};
      for (int i = 0; i + 3 < pixels.length; i += 4) {
        final r = pixels[i];
        final g = pixels[i + 1];
        final b = pixels[i + 2];
        final a = pixels[i + 3];
        if (a < 140) continue;

        final maxC = math.max(r, math.max(g, b));
        final minC = math.min(r, math.min(g, b));
        final sat = maxC == 0 ? 0.0 : (maxC - minC) / maxC;
        final lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
        if (lum > 0.92 || lum < 0.06) continue;

        final key = ((r >> 5) << 6) | ((g >> 5) << 3) | (b >> 5);
        final w = 1.0 + sat * 4.0;
        final cur = buckets[key];
        if (cur == null) {
          buckets[key] = (weight: w, r: r * w, g: g * w, b: b * w);
        } else {
          buckets[key] = (
            weight: cur.weight + w,
            r: cur.r + r * w,
            g: cur.g + g * w,
            b: cur.b + b * w,
          );
        }
      }

      if (buckets.isEmpty) return null;
      final best = buckets.values.reduce((a, b) => a.weight >= b.weight ? a : b);
      var c = Color.fromARGB(
        255,
        (best.r / best.weight).round().clamp(0, 255),
        (best.g / best.weight).round().clamp(0, 255),
        (best.b / best.weight).round().clamp(0, 255),
      );
      if (c.computeLuminance() > 0.45) {
        c = Color.lerp(c, Colors.black, 0.28)!;
      }
      return c;
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Color baseColor;
    if (widget.tile.customColor != null) {
      baseColor = Color(widget.tile.customColor!);
    } else if (widget.useIconColors) {
      baseColor = _iconColorCache[widget.tile.packageName] ??
          _builtInTileColors[widget.tile.packageName] ??
          widget.palette.accent;
    } else {
      baseColor = widget.palette.accent;
    }

    final isPlainIconTile = widget.plainAppIcons &&
        (widget.tile.kind == TileKind.app ||
            widget.tile.kind == TileKind.systemApp ||
            widget.tile.kind == TileKind.urlShortcut) &&
        widget.tile.packageName != 'system.zune';

    final bgColor = (isPlainIconTile || widget.transparentBackground)
        ? Colors.transparent
        : (widget.transparentForWallpaper
            ? baseColor.withValues(alpha: 0.72)
            : baseColor);

    final notifs = widget.liveData.notifications
        .where((n) => n.packageName == widget.tile.packageName && !n.isOngoing)
        .toList();
    final unreadCount = notifs.fold<int>(0, (s, n) => s + n.count);

    final showBorder =
        !isPlainIconTile && widget.transparentBackground && widget.transparentBorder;
    final softBorder = showBorder && widget.transparentBorderBlur > 0.02;
    final labelColor = isPlainIconTile && !widget.transparentForWallpaper
        ? widget.palette.foreground
        : Colors.white;

    final radius = widget.cornerRadius > 0
        ? BorderRadius.circular(widget.cornerRadius)
        : null;

    final tileBody = Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: radius,
      ),
      foregroundDecoration: (showBorder && !softBorder)
          ? BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: widget.palette.foreground.withValues(alpha: 0.25),
                width: 1.0,
              ),
            )
          : null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.dimOpacity > 0)
            Container(color: Colors.black.withValues(alpha: widget.dimOpacity)),
          if (softBorder)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _SoftBorderPainter(
                    color: widget.palette.foreground.withValues(alpha: 0.35),
                    blurFactor: widget.transparentBorderBlur,
                    cornerRadius: widget.cornerRadius,
                  ),
                ),
              ),
            ),
          _buildContent(notifs, unreadCount),
          if (widget.tile.size.canShowText &&
              !(widget.tile.size.isStrip &&
                  widget.tile.packageName == 'system.zune'))
            Positioned(
              left: 8,
              right: unreadCount > 0 ? 28 : 8,
              bottom: 6,
              child: Text(
                widget.tile.label.isNotEmpty
                    ? widget.tile.label
                    : (widget.appInfo?.name ?? ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: labelColor,
                ),
              ),
            ),
          if (unreadCount > 0 && widget.tile.size.canShowText)
            Positioned(
              right: 8,
              bottom: 6,
              child: _buildCountBadge(unreadCount),
            ),
        ],
      ),
    );

    if (radius != null) {
      return ClipRRect(
        borderRadius: radius,
        child: tileBody,
      );
    }
    return tileBody;
  }

  Widget _buildCountBadge(int unreadCount, {double fontSize = 14}) {
    return widget.showCounts
        ? Text(
            '$unreadCount',
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              height: 1.0,
              color: Colors.white,
            ),
          )
        : Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: widget.palette.accentOpposite,
              shape: BoxShape.circle,
            ),
          );
  }

  Widget _buildContent(List<ShadeEntry> notifs, int unreadCount) {
    final baseFace = _buildBaseFace(unreadCount);
    if (notifs.isEmpty ||
        !widget.tile.size.canShowText ||
        widget.tile.kind == TileKind.folder) {
      return baseFace;
    }

    final slideIndex = _flipTick % (1 + notifs.length);
    final Widget slideChild;
    final String slideKey;
    if (slideIndex == 0) {
      slideKey = 'base';
      slideChild = baseFace;
    } else {
      final notif = notifs[slideIndex - 1];
      slideKey = 'notif_${notif.key}_$slideIndex';
      slideChild = _buildNotificationSlide(notif);
    }

    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (currentChild, previousChildren) {
          return Stack(
            fit: StackFit.expand,
            children: [
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          );
        },
        transitionBuilder: (child, animation) {
          final isIncoming = child.key == ValueKey(slideKey);
          final offsetAnimation = Tween<Offset>(
            begin: isIncoming ? const Offset(0, 1) : const Offset(0, -1),
            end: Offset.zero,
          ).animate(animation);
          return SlideTransition(
            position: offsetAnimation,
            child: child,
          );
        },
        child: KeyedSubtree(
          key: ValueKey(slideKey),
          child: slideChild,
        ),
      ),
    );
  }

  Widget _buildNotificationSlide(ShadeEntry notif) {
    final isStrip = widget.tile.size.isStrip;
    final hasTitle = notif.title.isNotEmpty;
    final hasText = notif.text.isNotEmpty;
    final fallbackTitle =
        notif.appName.isNotEmpty ? notif.appName : widget.tile.label;

    return Padding(
      padding: isStrip
          ? const EdgeInsets.fromLTRB(10, 6, 28, 6)
          : const EdgeInsets.fromLTRB(10, 10, 10, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isStrip ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
          if (hasTitle || !hasText)
            Text(
              hasTitle ? notif.title : fallbackTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          if (hasText)
            Text(
              notif.text,
              maxLines: isStrip ? 1 : (widget.tile.size.rows >= 2 ? 3 : 2),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 12,
                color: Colors.white70,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBaseFace(int unreadCount) {
    switch (widget.tile.kind) {
      case TileKind.folder:
        return _buildFolderPreview();
      case TileKind.liveClock:
        return _buildClockTile();
      case TileKind.liveCalendar:
        return _buildCalendarTile();
      case TileKind.liveWeather:
        return _buildWeatherTile();
      case TileKind.liveNews:
        return _buildNewsTile();
      case TileKind.livePhotos:
        return _buildPhotosTile();
      case TileKind.livePeople:
        return _buildPeopleMosaic();
      case TileKind.liveBattery:
        return _buildBatteryTile();
      default:
        return _buildStandardTile(unreadCount);
    }
  }

  Widget _buildStandardTile(int unreadCount) {

    // Zune music player & action controllers on Start tile
    if (widget.tile.packageName == 'system.zune' &&
        widget.tile.size.canShowText) {
      return _buildMusicPlayerTile();
    }

    final is1x1 = !widget.tile.size.canShowText;
    final isStrip = widget.tile.size.isStrip;
    final isPlain = widget.plainAppIcons &&
        (widget.tile.kind == TileKind.app ||
            widget.tile.kind == TileKind.systemApp ||
            widget.tile.kind == TileKind.urlShortcut);
    final iconSize = isPlain
        ? (is1x1 ? 36.0 : (isStrip ? 36.0 : 48.0))
        : (is1x1 ? 28.0 : (isStrip ? 30.0 : 42.0));
    final svgTint = (isPlain && !widget.transparentForWallpaper)
        ? widget.palette.foreground
        : Colors.white;
    final svgPath = widget.tile.customIconAsset ??
        (widget.tile.kind == TileKind.systemApp
            ? systemSvgForPackage(widget.tile.packageName)
            : null);

    late final Widget iconWidget;
    if (svgPath != null) {
      iconWidget = SvgPicture.asset(
        svgPath,
        width: iconSize,
        height: iconSize,
        colorFilter: ColorFilter.mode(svgTint, BlendMode.srcIn),
      );
    } else if (widget.appInfo?.monochromeBytes != null) {
      iconWidget = Image.memory(
        widget.appInfo!.monochromeBytes!,
        width: isPlain ? iconSize : (is1x1 ? 28 : (isStrip ? 30 : 40)),
        height: isPlain ? iconSize : (is1x1 ? 28 : (isStrip ? 30 : 40)),
        color: svgTint,
      );
    } else if (widget.appInfo?.iconBytes != null) {
      iconWidget = Image.memory(
        widget.appInfo!.iconBytes!,
        width: iconSize,
        height: iconSize,
      );
    } else {
      iconWidget = SvgPicture.asset(
        systemSvgForPackage(widget.tile.packageName),
        width: isPlain ? iconSize : (is1x1 ? 28 : (isStrip ? 30 : 36)),
        height: isPlain ? iconSize : (is1x1 ? 28 : (isStrip ? 30 : 36)),
        colorFilter: ColorFilter.mode(svgTint, BlendMode.srcIn),
      );
    }

    if (is1x1 && unreadCount > 0) {
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              iconWidget,
              const SizedBox(height: 2),
              _buildCountBadge(unreadCount, fontSize: 12),
            ],
          ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: isStrip ? 16 : (widget.tile.size.canShowText ? 12 : 0),
        ),
        child: iconWidget,
      ),
    );
  }

  static String _formatDuration(Duration d) {
    final totalSeconds = d.inSeconds.clamp(0, 359999);
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = hours > 0 ? minutes.toString().padLeft(2, '0') : '$minutes';
    final ss = seconds.toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  }

  Widget _buildMusicPlayerTile() {
    final title = widget.liveData.nowPlayingTitle ?? 'Music';
    final artist = widget.liveData.nowPlayingArtist ?? 'Tap to open';
    final isStrip = widget.tile.size.isStrip;
    final durMs = widget.liveData.nowPlayingDuration.inMilliseconds;
    final maxMs = durMs > 0 ? durMs.toDouble() : 1.0;

    Widget seekSlider(double posMs, double sliderMaxMs, int sliderDurMs) {
      final frac = sliderMaxMs > 0 ? (posMs / sliderMaxMs).clamp(0.0, 1.0) : 0.0;
      final canSeek = sliderDurMs > 0 && widget.onMediaSeek != null;
      return WavySeekBar(
        value: frac,
        isPlaying: widget.liveData.nowPlayingActive,
        activeColor: Colors.white,
        inactiveColor: Colors.white30,
        enabled: canSeek,
        height: 16.0,
        strokeWidth: 1.6,
        waveAmplitude: 1.8,
        thumbHeight: 10.0,
        onChanged: (f) => setState(() => _dragSeekMs = f * sliderMaxMs),
        onChangeEnd: (f) {
          setState(() => _dragSeekMs = null);
          widget.onMediaSeek?.call(Duration(milliseconds: (f * sliderMaxMs).round()));
        },
      );
    }

    if (isStrip) {
      final nextTitle = widget.liveData.nextTrackTitle;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: _MarqueeText(
                    text: title,
                    speedPxPerSec: 38.0,
                    style: const TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (nextTitle != null && widget.tile.size.cols >= 3) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MarqueeText(
                      text: 'Next: $nextTitle',
                      speedPxPerSec: 22.0,
                      style: const TextStyle(
                        fontFamily: 'SegoeUI',
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            ValueListenableBuilder<Duration>(
              valueListenable: MusicPlayerService.instance.positionNotifier,
              builder: (_, pos, __) {
                final dur = MusicPlayerService.instance.duration > Duration.zero
                    ? MusicPlayerService.instance.duration
                    : widget.liveData.nowPlayingDuration;
                final liveDurMs = dur.inMilliseconds;
                final liveMaxMs = liveDurMs > 0 ? liveDurMs.toDouble() : 1.0;
                final rawPosMs = _dragSeekMs ?? pos.inMilliseconds.toDouble();
                final posMs = rawPosMs.clamp(0.0, liveMaxMs);
                final displayPos = Duration(milliseconds: posMs.round());
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$artist • ${_formatDuration(displayPos)}/${_formatDuration(dur)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'SegoeUI',
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.white70,
                      ),
                    ),
                    seekSlider(posMs, liveMaxMs, liveDurMs),
                  ],
                );
              },
            ),
          ],
        ),
      );
    }

    final nextTitle = widget.liveData.nextTrackTitle;
    final nextArtist = widget.liveData.nextTrackArtist;
    final nextPreview = nextTitle == null
        ? null
        : (widget.tile.size.cols >= 3 && (nextArtist?.isNotEmpty ?? false)
            ? 'Next: $nextTitle • $nextArtist'
            : 'Next: $nextTitle');

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SvgPicture.asset(
                'assets/custom_icons_8/appbar.music.svg',
                width: 16,
                height: 16,
                colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _MarqueeText(
                  text: title,
                  speedPxPerSec: 38.0,
                  style: const TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          Text(
            artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
          const Spacer(),
          if (nextPreview != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: _MarqueeText(
                text: nextPreview,
                speedPxPerSec: 22.0,
                style: const TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Colors.white70,
                ),
              ),
            ),
          ValueListenableBuilder<Duration>(
            valueListenable: MusicPlayerService.instance.positionNotifier,
            builder: (_, pos, __) {
              final dur = MusicPlayerService.instance.duration > Duration.zero
                  ? MusicPlayerService.instance.duration
                  : widget.liveData.nowPlayingDuration;
              final liveDurMs = dur.inMilliseconds;
              final liveMaxMs = liveDurMs > 0 ? liveDurMs.toDouble() : 1.0;
              final rawPosMs = _dragSeekMs ?? pos.inMilliseconds.toDouble();
              final posMs = rawPosMs.clamp(0.0, liveMaxMs);
              final displayPos = Duration(milliseconds: posMs.round());
              return Column(
                children: [
                  seekSlider(posMs, liveMaxMs, liveDurMs),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatDuration(displayPos),
                        style: const TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        _formatDuration(dur),
                        style: const TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFolderPreview() {
    final children = widget.folderChildren;
    if (children.isEmpty) {
      return Center(
        child: SvgPicture.asset(
          'assets/custom_icons_8/appbar.folder.svg',
          width: 34,
          height: 34,
          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        ),
      );
    }
    final count = math.min(children.length, 4);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 22),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
        ),
        itemCount: count,
        itemBuilder: (context, idx) {
          final c = children[idx];
          return Container(
            color: Colors.white.withValues(alpha: 0.14),
            padding: const EdgeInsets.all(5),
            child: SvgPicture.asset(
              c.customIconAsset ?? systemSvgForPackage(c.packageName),
              colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
            ),
          );
        },
      ),
    );
  }

  Widget _buildClockTile() {
    final now = DateTime.now();
    if (!widget.tile.size.canShowText) {
      return Center(
        child: Text(
          DateFormat('HH:mm').format(now),
          style: const TextStyle(
            fontFamily: 'SegoeUI',
            fontSize: 18,
            fontWeight: FontWeight.w300,
            color: Colors.white,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            DateFormat('HH:mm').format(now),
            style: const TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 32,
              fontWeight: FontWeight.w300,
              height: 1.05,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            widget.liveData.nextAlarm ?? DateFormat('EEE, d MMM').format(now),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 12,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarTile() {
    final now = DateTime.now();
    if (!widget.tile.size.canShowText) {
      return Center(
        child: Text(
          '${now.day}',
          style: const TextStyle(
            fontFamily: 'SegoeUI',
            fontSize: 26,
            fontWeight: FontWeight.w300,
            color: Colors.white,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('EEEE').format(now),
                style: const TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 13,
                  color: Colors.white70,
                ),
              ),
              Text(
                '${now.day}',
                style: const TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 36,
                  fontWeight: FontWeight.w300,
                  height: 1.0,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          if (widget.tile.size.cols >= 3) ...[
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                DateFormat('MMMM yyyy').format(now),
                style: const TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 14,
                  fontWeight: FontWeight.w300,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWeatherTile() {
    final temp = widget.liveData.temperatureC != null
        ? '${widget.liveData.temperatureC!.round()}°'
        : '--°';
    if (!widget.tile.size.canShowText) {
      return Center(
        child: Text(
          temp,
          style: const TextStyle(
            fontFamily: 'SegoeUI',
            fontSize: 22,
            fontWeight: FontWeight.w300,
            color: Colors.white,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                temp,
                style: const TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 32,
                  fontWeight: FontWeight.w300,
                  height: 1.0,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              SvgPicture.asset(
                'assets/custom_icons_8/appbar.weather.sun.svg',
                width: 28,
                height: 28,
                colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.liveData.weatherCity} • ${widget.liveData.weatherCondition}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 12,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewsTile() {
    if (!widget.tile.size.canShowText) {
      return Center(
        child: SvgPicture.asset(
          'assets/custom_icons_8/appbar.newspaper.svg',
          width: 28,
          height: 28,
          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.liveData.headlineSource ?? 'NEWS',
            maxLines: 1,
            style: const TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            widget.liveData.headlineTitle ?? 'Tap to read top stories',
            maxLines: widget.tile.size.isStrip ? 1 : 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotosTile() {
    final idx = (_flipTick % 32) + 1;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 700),
          child: Image.asset(
            'assets/wallpapers/Lumia Wallpaper $idx.jpg',
            key: ValueKey(idx),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),
        ),
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black.withValues(alpha: 0.45),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPeopleMosaic() {
    final initials = widget.liveData.contactInitials;
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 1,
        crossAxisSpacing: 1,
      ),
      itemCount: 9,
      itemBuilder: (context, i) {
        final shifted = (i + _flipTick) % initials.length;
        final shade = (i % 3 == 0)
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.08);
        return Container(
          color: shade,
          alignment: Alignment.center,
          child: Text(
            initials[shifted],
            style: const TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        );
      },
    );
  }

  Widget _buildBatteryTile() {
    return Center(
      child: Padding(
        padding: EdgeInsets.only(bottom: widget.tile.size.canShowText ? 12 : 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${widget.liveData.batteryLevel}%',
              style: const TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 22,
                fontWeight: FontWeight.w300,
                color: Colors.white,
              ),
            ),
            if (widget.liveData.isCharging)
              const Icon(Icons.bolt, size: 14, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class _MarqueeText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final double speedPxPerSec;

  const _MarqueeText({
    required this.text,
    required this.style,
    this.speedPxPerSec = 36.0,
  });

  @override
  State<_MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<_MarqueeText>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _elapsedSec = ValueNotifier<double>(0.0);
  double _textWidth = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _elapsedSec.value = elapsed.inMicroseconds / 1000000.0;
    })..start();
  }

  @override
  void didUpdateWidget(_MarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _textWidth = 0;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _elapsedSec.dispose();
    super.dispose();
  }

  void _measureText() {
    if (_textWidth > 0) return;
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: widget.style),
      maxLines: 1,
      textDirection: Directionality.of(context),
    )..layout();
    _textWidth = painter.width;
  }

  @override
  Widget build(BuildContext context) {
    _measureText();
    final lineHeight = (widget.style.fontSize ?? 14) * 1.35;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : 120.0;
        final totalDist = math.max(1.0, maxWidth + _textWidth);
        return SizedBox(
          height: lineHeight,
          width: maxWidth,
          child: ClipRect(
            child: ValueListenableBuilder<double>(
              valueListenable: _elapsedSec,
              builder: (context, sec, child) {
                final traveled = (sec * widget.speedPxPerSec) % totalDist;
                final dx = maxWidth - traveled;
                return Transform.translate(
                  offset: Offset(dx, 0),
                  child: child,
                );
              },
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                maxWidth: double.infinity,
                child: Text(
                  widget.text,
                  maxLines: 1,
                  softWrap: false,
                  style: widget.style,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
