import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import '../../models/app_info.dart';
import '../../services/platform_bridge.dart';
import '../wp81_palette.dart';

/// Windows Phone 8.1 Action Center pulled down from the top of the shell.
class WP81ActionCenter extends StatefulWidget {
  final WP81Palette palette;
  final SystemStatus status;
  final List<ShadeEntry> notifications;
  final String? nowPlayingTitle;
  final String? nowPlayingArtist;
  final bool nowPlayingActive;
  final VoidCallback? onMediaPlayPause;
  final VoidCallback? onMediaNext;
  final VoidCallback? onMediaPrev;
  final ValueChanged<ShadeEntry>? onOpenNotification;
  final ValueChanged<ShadeEntry>? onDismissNotification;
  final VoidCallback? onClearAll;
  final VoidCallback? onAllSettings;
  final VoidCallback? onOpenCamera;
  final VoidCallback onClose;
  final bool showQuickActions;

  const WP81ActionCenter({
    super.key,
    required this.palette,
    required this.status,
    required this.notifications,
    this.nowPlayingTitle,
    this.nowPlayingArtist,
    this.nowPlayingActive = false,
    this.onMediaPlayPause,
    this.onMediaNext,
    this.onMediaPrev,
    this.onOpenNotification,
    this.onDismissNotification,
    this.onClearAll,
    this.onAllSettings,
    this.onOpenCamera,
    required this.onClose,
    this.showQuickActions = true,
  });

  @override
  State<WP81ActionCenter> createState() => _WP81ActionCenterState();
}

class _WP81ActionCenterState extends State<WP81ActionCenter> {
  bool _ongoingExpanded = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final active = widget.notifications.where((n) => !n.isOngoing).toList();
    final ongoing = widget.notifications.where((n) => n.isOngoing).toList();

    return Container(
      color: p.background,
      child: Column(
        children: [
          // 4 Quick Actions
          if (widget.showQuickActions)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Row(
                children: [
                  _QuickActionTile(
                    label: 'Wi-Fi',
                    svgAsset: 'assets/custom_icons_8/appbar.connection.wifi.variant.svg',
                    active: widget.status.wifiEnabled,
                    palette: p,
                    onTap: () => PlatformBridge.openQuickSetting('wifi'),
                  ),
                  const SizedBox(width: 6),
                  _QuickActionTile(
                    label: 'Bluetooth',
                    svgAsset: 'assets/custom_icons_8/appbar.connection.bluetooth.svg',
                    active: widget.status.bluetoothConnected,
                    palette: p,
                    onTap: () => PlatformBridge.openQuickSetting('bluetooth'),
                  ),
                  const SizedBox(width: 6),
                  _QuickActionTile(
                    label: 'Airplane',
                    svgAsset: 'assets/custom_icons_8/appbar.plane.rotated.45.svg',
                    active: widget.status.airplaneMode,
                    palette: p,
                    onTap: () => PlatformBridge.openQuickSetting('airplane'),
                  ),
                  const SizedBox(width: 6),
                  _QuickActionTile(
                    label: 'Camera',
                    svgAsset: 'assets/custom_icons_8/appbar.camera.svg',
                    active: false,
                    palette: p,
                    onTap: widget.onOpenCamera ?? () => PlatformBridge.openQuickSetting('camera'),
                  ),
                ],
              ),
            ),

          // Mini Player (shown if something is playing or loaded)
          if (widget.nowPlayingTitle != null)
            Container(
              margin: const EdgeInsets.fromLTRB(10, 2, 10, 8),
              padding: const EdgeInsets.all(10),
              color: p.chrome,
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    color: p.accent,
                    padding: const EdgeInsets.all(10),
                    child: SvgPicture.asset(
                      'assets/custom_icons_8/appbar.music.svg',
                      colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.nowPlayingTitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: p.onChrome,
                          ),
                        ),
                        Text(
                          widget.nowPlayingArtist ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 12,
                            color: p.foregroundSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.skip_previous, color: p.onChrome),
                    onPressed: widget.onMediaPrev,
                  ),
                  IconButton(
                    icon: Icon(
                      widget.nowPlayingActive ? Icons.pause : Icons.play_arrow,
                      color: p.onChrome,
                    ),
                    onPressed: widget.onMediaPlayPause,
                  ),
                  IconButton(
                    icon: Icon(Icons.skip_next, color: p.onChrome),
                    onPressed: widget.onMediaNext,
                  ),
                ],
              ),
            ),

          // Clear All & All Settings row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              children: [
                InkWell(
                  onTap: widget.onClearAll,
                  child: Row(
                    children: [
                      Icon(Icons.close, size: 15, color: p.foregroundSubtle),
                      const SizedBox(width: 6),
                      Text(
                        'clear all',
                        style: TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 14,
                          color: p.foreground,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: () {
                    widget.onClose();
                    widget.onAllSettings?.call();
                  },
                  child: Row(
                    children: [
                      SvgPicture.asset(
                        'assets/custom_icons_8/appbar.cog.svg',
                        width: 15,
                        height: 15,
                        colorFilter: ColorFilter.mode(p.foregroundSubtle, BlendMode.srcIn),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'all settings',
                        style: TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 14,
                          color: p.foreground,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, color: p.inactive),

          // Notifications list
          Expanded(
            child: active.isEmpty && ongoing.isEmpty
                ? Center(
                    child: InkWell(
                      onTap: PlatformBridge.openNotificationAccessSettings,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'no notifications',
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 18,
                            fontWeight: FontWeight.w300,
                            color: p.foregroundSubtle,
                          ),
                        ),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    children: [
                      for (final n in active)
                        Dismissible(
                          key: ValueKey(n.key),
                          onDismissed: (_) => widget.onDismissNotification?.call(n),
                          child: InkWell(
                            onTap: () => widget.onOpenNotification?.call(n),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    color: p.accent,
                                    alignment: Alignment.center,
                                    child: Text(
                                      n.appName.isNotEmpty
                                          ? n.appName[0].toUpperCase()
                                          : '•',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                n.appName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'SegoeUI',
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: p.accent,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              DateFormat('HH:mm').format(
                                                DateTime.fromMillisecondsSinceEpoch(
                                                  n.timestampMs > 0
                                                      ? n.timestampMs
                                                      : DateTime.now().millisecondsSinceEpoch,
                                                ),
                                              ),
                                              style: TextStyle(
                                                fontFamily: 'SegoeUI',
                                                fontSize: 11,
                                                color: p.foregroundSubtle,
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (n.title.isNotEmpty)
                                          Text(
                                            n.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'SegoeUI',
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: p.foreground,
                                            ),
                                          ),
                                        if (n.text.isNotEmpty)
                                          Text(
                                            n.text,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'SegoeUI',
                                              fontSize: 13,
                                              color: p.foregroundSubtle,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (ongoing.isNotEmpty) ...[
                        Divider(color: p.inactive),
                        InkWell(
                          onTap: () => setState(() => _ongoingExpanded = !_ongoingExpanded),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Text(
                                  'ongoing (${ongoing.length})',
                                  style: TextStyle(
                                    fontFamily: 'SegoeUI',
                                    fontSize: 14,
                                    color: p.foregroundSubtle,
                                  ),
                                ),
                                const Spacer(),
                                Icon(
                                  _ongoingExpanded
                                      ? Icons.keyboard_arrow_up
                                      : Icons.keyboard_arrow_down,
                                  color: p.foregroundSubtle,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_ongoingExpanded)
                          for (final n in ongoing)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Text(
                                '${n.appName}: ${n.title} ${n.text}',
                                style: TextStyle(
                                  fontFamily: 'SegoeUI',
                                  fontSize: 13,
                                  color: p.foregroundSubtle,
                                ),
                              ),
                            ),
                      ],
                    ],
                  ),
          ),

          // Accent grabber along the bottom
          GestureDetector(
            onTap: widget.onClose,
            onVerticalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0) < -100) widget.onClose();
            },
            child: Container(
              height: 22,
              width: double.infinity,
              color: p.accent,
              alignment: Alignment.center,
              child: Container(
                width: 36,
                height: 3,
                color: Colors.white.withValues(alpha: 0.75),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final String label;
  final String svgAsset;
  final bool active;
  final WP81Palette palette;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.label,
    required this.svgAsset,
    required this.active,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active ? palette.accent : palette.chrome;
    final fg = active ? Colors.white : palette.onChrome;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 54,
          color: bg,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset(
                svgAsset,
                width: 20,
                height: 20,
                colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 10,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
