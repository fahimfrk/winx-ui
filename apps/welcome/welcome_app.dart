import 'package:flutter/material.dart';
import '../../services/platform_bridge.dart';
import '../../wp81/wp81_palette.dart';

/// Welcome / First-run setup, What's New & Permissions page.
class WelcomeApp extends StatefulWidget {
  final WP81Palette palette;
  final bool isFirstRun;
  final Future<void> Function()? onCompleteSetup;
  final ValueChanged<String>? onOpenUrl;

  const WelcomeApp({
    super.key,
    required this.palette,
    this.isFirstRun = false,
    this.onCompleteSetup,
    this.onOpenUrl,
  });

  @override
  State<WelcomeApp> createState() => _WelcomeAppState();
}

class _WelcomeAppState extends State<WelcomeApp> with WidgetsBindingObserver {
  static const String _latestRelease = 'winxui · v1.0.4';
  static const String _releaseNotes =
      'winxui is a Windows Phone 8.1 Metro-inspired Android home launcher.\n\n'
      '• Start screen with customizable live tiles, folders, wallpapers, blur, dimming, transparency, and rounded corners\n'
      '• Alphabetical App List & Grid View with Jump Grid and instant search\n'
      '• Action Center with quick actions, mini media player, and grouped notifications\n'
      '• Built-in Metro apps (Music, Files, Alarms & more) plus WP8.1 Keyboard';

  bool _isDefaultLauncher = false;
  bool _hasNotificationAccess = false;
  bool _hasUsageAccess = false;
  bool _completing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
    }
  }

  Future<void> _refreshPermissions() async {
    final results = await Future.wait([
      PlatformBridge.isDefaultLauncher(),
      PlatformBridge.isNotificationAccessGranted(),
      PlatformBridge.isUsageAccessGranted(),
    ]);
    if (!mounted) return;
    setState(() {
      _isDefaultLauncher = results[0];
      _hasNotificationAccess = results[1];
      _hasUsageAccess = results[2];
    });
  }

  Future<void> _finishSetup() async {
    if (_completing) return;
    setState(() => _completing = true);
    try {
      await widget.onCompleteSetup?.call();
    } finally {
      if (mounted) setState(() => _completing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return Container(
      color: p.background,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
        children: [
          Text(
            widget.isFirstRun ? 'WELCOME SETUP' : 'WELCOME',
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.foreground,
            ),
          ),
          Text(
            'windows phone',
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 40,
              fontWeight: FontWeight.w300,
              color: p.foreground,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _latestRelease,
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 16,
              color: p.accent,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            "what's new",
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 22,
              fontWeight: FontWeight.w300,
              color: p.foreground,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _releaseNotes,
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 13.5,
              height: 1.45,
              color: p.foregroundSubtle,
            ),
          ),
          if (widget.onOpenUrl != null) ...[
            const SizedBox(height: 12),
            _simplePermBtn(
              'Official GitHub repository',
              'View repositories in Internet Explorer',
              () => widget.onOpenUrl!(
                'https://github.com/fahimfrk?tab=repositories',
              ),
              p,
            ),
          ],
          const SizedBox(height: 22),
          Text(
            'required permissions',
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 22,
              fontWeight: FontWeight.w300,
              color: p.foreground,
            ),
          ),
          const SizedBox(height: 10),
          _permCard(
            step: '1. Default launcher',
            status: _isDefaultLauncher ? 'Active' : 'Not set',
            granted: _isDefaultLauncher,
            why:
                'Makes winxui your main Android home screen so pressing Home or swiping up keeps your Start screen and App List active.',
            actionLabel: _isDefaultLauncher ? 'Default set' : 'Set default launcher',
            onTap: PlatformBridge.requestDefaultLauncher,
            p: p,
          ),
          const SizedBox(height: 12),
          _permCard(
            step: '2. Notification access',
            status: _hasNotificationAccess ? 'Granted' : 'Not granted',
            granted: _hasNotificationAccess,
            why:
                'Allows the launcher to pull active Android notifications so Start tiles can display live notification slides, unread counts, and Action Center alerts.',
            actionLabel: _hasNotificationAccess
                ? 'Notification access granted'
                : 'Allow notification access',
            onTap: PlatformBridge.openNotificationAccessSettings,
            p: p,
          ),
          const SizedBox(height: 12),
          _permCard(
            step: '3. Battery & app usage analysis',
            status: _hasUsageAccess ? 'Granted' : 'Not granted',
            granted: _hasUsageAccess,
            why:
                'Reads your device battery/app usage report (Usage Access) so the launcher can detect your most frequently used apps and automatically pin them to your Start screen (excluding built-in utilities like Alarms and Launcher Settings).',
            actionLabel: _hasUsageAccess
                ? 'Usage analysis granted'
                : 'Allow battery usage analysis',
            onTap: PlatformBridge.openUsageAccessSettings,
            p: p,
          ),
          const SizedBox(height: 18),
          if (widget.onCompleteSetup != null)
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: _completing ? null : _finishSetup,
                style: TextButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: Colors.white,
                  shape: const RoundedRectangleBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text(
                  _completing
                      ? 'Analysing usage & pinning apps...'
                      : 'Finish setup & auto-pin top apps',
                  style: const TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 18),
          Text(
            'optional',
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 18,
              fontWeight: FontWeight.w300,
              color: p.foreground,
            ),
          ),
          const SizedBox(height: 6),
          _simplePermBtn(
            'Default browser',
            'Open web links in Internet Explorer',
            PlatformBridge.requestDefaultBrowser,
            p,
          ),
          _simplePermBtn(
            'Keyboard settings',
            'Enable the WP8.1 Keyboard as an input method',
            PlatformBridge.openKeyboardSettings,
            p,
          ),
        ],
      ),
    );
  }

  Widget _permCard({
    required String step,
    required String status,
    required bool granted,
    required String why,
    required String actionLabel,
    required VoidCallback onTap,
    required WP81Palette p,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.chrome,
        border: Border.all(
          color: granted ? p.accent : p.foreground.withValues(alpha: 0.2),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  step,
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: p.onChrome,
                  ),
                ),
              ),
              Text(
                status,
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: granted ? p.accent : p.foregroundSubtle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            why,
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 13,
              height: 1.4,
              color: p.foregroundSubtle,
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
              backgroundColor: granted ? p.background : p.accent,
              foregroundColor: granted ? p.foreground : Colors.white,
              shape: const RoundedRectangleBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            child: Text(
              actionLabel,
              style: const TextStyle(fontFamily: 'SegoeUI', fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _simplePermBtn(
    String title,
    String sub,
    VoidCallback onTap,
    WP81Palette p,
  ) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontSize: 17, color: p.accent)),
            Text(sub, style: TextStyle(fontSize: 13, color: p.foregroundSubtle)),
          ],
        ),
      ),
    );
  }
}
