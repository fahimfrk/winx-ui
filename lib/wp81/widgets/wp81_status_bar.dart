import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import '../../models/app_info.dart';
import '../wp81_palette.dart';

/// WP8.1 Status Bar along the top of the shell.
///
/// Shows signal bars, network bearer, bluetooth/airplane marks, notification
/// silhouettes, battery glyph, and clock; expands to a second line with
/// carrier, exact battery %, and date when Action Center is open.
class WP81StatusBar extends StatefulWidget {
  static const double heightDp = 24.0;
  static const double expandedHeightDp = 46.0;

  final WP81Palette palette;
  final SystemStatus status;
  final List<ShadeEntry> notifications;
  final bool expanded;
  final VoidCallback? onPullDown;
  final VoidCallback? onPushUp;

  const WP81StatusBar({
    super.key,
    required this.palette,
    required this.status,
    required this.notifications,
    this.expanded = false,
    this.onPullDown,
    this.onPushUp,
  });

  @override
  State<WP81StatusBar> createState() => _WP81StatusBarState();
}

class _WP81StatusBarState extends State<WP81StatusBar> with WidgetsBindingObserver {
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _scheduleMinuteTick();
    }
  }

  void _scheduleMinuteTick() {
    final now = DateTime.now();
    final elapsed = Duration(seconds: now.second, milliseconds: now.millisecond);
    _clockTimer = Timer(const Duration(minutes: 1) - elapsed, () {
      setState(() => _now = DateTime.now());
      _scheduleMinuteTick();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _clockTimer?.cancel();
    if (state == AppLifecycleState.resumed) {
      setState(() => _now = DateTime.now());
      _scheduleMinuteTick();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.palette.foreground;
    final subtle = widget.palette.foregroundSubtle;
    final timeStr = DateFormat('HH:mm').format(_now);
    final dateStr = DateFormat('dd/MM').format(_now);

    final distinctApps = <String>{};
    for (final n in widget.notifications) {
      if (!n.isOngoing) distinctApps.add(n.packageName);
      if (distinctApps.length >= 4) break;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v > 120) {
          widget.onPullDown?.call();
        } else if (v < -120) {
          widget.onPushUp?.call();
        }
      },
      onTap: widget.onPullDown,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: widget.expanded
            ? WP81StatusBar.expandedHeightDp
            : WP81StatusBar.heightDp,
        color: widget.palette.background,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: WP81StatusBar.heightDp,
              child: Row(
                children: [
                  _SignalBars(
                    bars: widget.status.airplaneMode ? 0 : widget.status.signalBars,
                    color: fg,
                    inactiveColor: widget.palette.inactive,
                  ),
                  const SizedBox(width: 5),
                  if (!widget.status.airplaneMode &&
                      widget.status.networkType.isNotEmpty)
                    Text(
                      widget.status.networkType,
                      style: TextStyle(
                        fontFamily: 'SegoeUI',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  if (widget.status.airplaneMode) ...[
                    const SizedBox(width: 4),
                    SvgPicture.asset(
                      'assets/custom_icons_8/appbar.plane.rotated.45.svg',
                      width: 13,
                      height: 13,
                      colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
                    ),
                  ],
                  if (widget.status.bluetoothConnected) ...[
                    const SizedBox(width: 4),
                    SvgPicture.asset(
                      'assets/custom_icons_8/appbar.connection.bluetooth.svg',
                      width: 13,
                      height: 13,
                      colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
                    ),
                  ],
                  const SizedBox(width: 6),
                  for (var i = 0; i < distinctApps.length; i++) ...[
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        color: widget.palette.accent,
                        shape: BoxShape.rectangle,
                      ),
                    ),
                  ],
                  const Spacer(),
                  _BatteryGlyph(
                    level: widget.status.batteryLevel,
                    charging: widget.status.isCharging,
                    color: fg,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    timeStr,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.expanded)
              SizedBox(
                height: 20,
                child: Row(
                  children: [
                    Text(
                      widget.status.carrierName,
                      style: TextStyle(
                        fontFamily: 'SegoeUI',
                        fontSize: 11,
                        color: subtle,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${widget.status.batteryLevel}%  $dateStr',
                      style: TextStyle(
                        fontFamily: 'SegoeUI',
                        fontSize: 11,
                        color: subtle,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SignalBars extends StatelessWidget {
  final int bars;
  final Color color;
  final Color inactiveColor;

  const _SignalBars({
    required this.bars,
    required this.color,
    required this.inactiveColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(4, (i) {
        final active = i < bars;
        return Container(
          width: 2.5,
          height: 4.0 + i * 2.5,
          margin: const EdgeInsets.only(right: 1.5),
          color: active ? color : inactiveColor,
        );
      }),
    );
  }
}

class _BatteryGlyph extends StatelessWidget {
  final int level;
  final bool charging;
  final Color color;

  const _BatteryGlyph({
    required this.level,
    required this.charging,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 10,
          padding: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            border: Border.all(color: color, width: 1.2),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: (level / 100.0).clamp(0.05, 1.0),
              child: Container(
                color: level <= 15 ? const Color(0xFFE51400) : color,
              ),
            ),
          ),
        ),
        Container(width: 2, height: 5, color: color),
        if (charging) ...[
          const SizedBox(width: 2),
          Icon(Icons.bolt, size: 11, color: color),
        ],
      ],
    );
  }
}
