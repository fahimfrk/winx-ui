import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../apps/alarms/alarms_app.dart';
import '../apps/battery/battery_app.dart';
import '../apps/calculator/calculator_app.dart';
import '../apps/cortana/cortana_app.dart';
import '../apps/files/metro_files_app.dart';
import '../apps/iexplore/metro_ie_app.dart';
import '../apps/messaging/messaging_app.dart';
import '../apps/minesweeper/metro_minesweeper_app.dart';
import '../apps/news/news_app.dart';
import '../apps/notepad/metro_notepad_app.dart';
import '../apps/people/people_app.dart';
import '../apps/phone/phone_app.dart';
import '../apps/solitaire/metro_solitaire_app.dart';
import '../apps/weather/weather_app.dart';
import '../apps/welcome/welcome_app.dart';
import '../apps/zune/zune_app.dart';
import '../models/app_info.dart';
import '../services/music_player_service.dart';
import '../services/platform_bridge.dart';
import 'app_list_view.dart';
import 'keyboard/keyboard_settings_page.dart';
import 'live_tile_faces.dart';
import 'start_screen_view.dart';
import 'widgets/metro_controls.dart';
import 'widgets/metro_scroll_behavior.dart';
import 'widgets/metro_transitions.dart';
import 'widgets/wp81_action_center.dart';
import 'widgets/wp81_nav_bar.dart';
import 'widgets/wp81_overlays.dart';
import 'widgets/wp81_status_bar.dart';
import 'wp81_palette.dart';
import 'wp81_settings.dart';
import 'wp81_settings_view.dart';

class _OpenTask {
  final String packageName;
  final String title;
  final Widget page;
  final GlobalKey? backKey;
  _OpenTask(this.packageName, this.title, this.page, {this.backKey});
}

/// The Windows Phone 8.1 Metro Shell.
class WP81Shell extends StatefulWidget {
  final WP81Settings settings;
  const WP81Shell({super.key, required this.settings});

  @override
  State<WP81Shell> createState() => _WP81ShellState();
}

class _WP81ShellState extends State<WP81Shell> with WidgetsBindingObserver {
  final PageController _pageCtrl = PageController();
  final GlobalKey<StartScreenViewState> _startKey = GlobalKey();
  final GlobalKey<AppListViewState> _appListKey = GlobalKey();
  final GlobalKey<WP81SettingsViewState> _settingsKey = GlobalKey();

  List<AppInfo> _apps = PlatformBridge.builtInApps();
  SystemStatus _status = const SystemStatus();
  List<ShadeEntry> _notifications = [];
  LiveTileData _liveData = const LiveTileData();

  final List<_OpenTask> _tasks = [];
  int? _activeTaskIdx;
  final List<String> _navHistory = [];
  bool _taskSwitcherOpen = false;
  bool _settingsOpen = false;
  bool _kbSettingsOpen = false;
  bool _actionCenterOpen = false;
  bool _navForward = true;
  Tile? _editingTile;

  // Overlays
  ({String? title, List<WP81MenuItem> items})? _contextMenu;
  ({Color? current, ValueChanged<Color?> onPicked})? _colorPicker;
  ValueChanged<String?>? _iconPicker;
  ({String title, String? initial, ValueChanged<String> onConfirm})? _inputDialog;
  ({String title, String message})? _toast;
  Timer? _toastTimer;
  Timer? _pollTimer;
  bool _refreshingApps = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PlatformBridge.setOnAppsChangedListener(_refreshApps);
    PlatformBridge.setOnHomePressedListener(_handleStart);
    MusicPlayerService.instance.addListener(_onMusicChanged);
    MusicPlayerService.instance.loadMedia();
    _refreshApps();
    _refreshSystem();
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) => _refreshSystem());
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkFirstRunOnboarding());
  }

  void _checkFirstRunOnboarding() {
    if (!mounted || widget.settings.onboardingCompleted) return;
    _openSystemProgram('system.welcome', 'Welcome');
  }

  Future<void> _completeFirstRunSetup() async {
    await _refreshApps();
    final top = await PlatformBridge.getTopUsedApps(limit: 10);
    await widget.settings.autoPinTopApps(top, _apps);
    await widget.settings.setOnboardingCompleted(true);
    if (!mounted) return;
    _handleStart();
    _showToast('Start screen', 'Pinned your most-used apps');
  }

  void _onMusicChanged() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _onMusicChanged());
      return;
    }
    final m = MusicPlayerService.instance;
    setState(() {
      _liveData = LiveTileData(
        temperatureC: _liveData.temperatureC,
        weatherCondition: _liveData.weatherCondition,
        weatherCity: _liveData.weatherCity,
        headlineTitle: _liveData.headlineTitle,
        headlineSource: _liveData.headlineSource,
        nextAlarm: _liveData.nextAlarm,
        batteryLevel: _liveData.batteryLevel,
        isCharging: _liveData.isCharging,
        nowPlayingTitle: m.nowPlayingTitle,
        nowPlayingArtist: m.nowPlayingArtist,
        nowPlayingActive: m.isPlaying,
        nowPlayingPosition: m.position,
        nowPlayingDuration: m.duration,
        nextTrackTitle: m.nextTrackTitle,
        nextTrackArtist: m.nextTrackArtist,
        notifications: _liveData.notifications,
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshSystem();
    }
  }

  @override
  void dispose() {
    PlatformBridge.setOnAppsChangedListener(null);
    PlatformBridge.setOnHomePressedListener(null);
    MusicPlayerService.instance.removeListener(_onMusicChanged);
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _toastTimer?.cancel();
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshApps() async {
    if (_refreshingApps) return;
    _refreshingApps = true;
    try {
      final list = await PlatformBridge.getInstalledApps();
      if (mounted) setState(() => _apps = list);
    } finally {
      _refreshingApps = false;
    }
  }

  Future<void> _refreshSystem() async {
    final st = await PlatformBridge.getSystemStatus();
    final notifs = await PlatformBridge.getNotifications();
    if (!mounted) return;

    final statusChanged = st.batteryLevel != _status.batteryLevel ||
        st.isCharging != _status.isCharging ||
        st.wifiEnabled != _status.wifiEnabled ||
        st.signalBars != _status.signalBars ||
        st.networkType != _status.networkType ||
        st.bluetoothConnected != _status.bluetoothConnected ||
        st.airplaneMode != _status.airplaneMode;

    bool notifsChanged = notifs.length != _notifications.length;
    if (!notifsChanged) {
      for (int i = 0; i < notifs.length; i++) {
        if (notifs[i].key != _notifications[i].key ||
            notifs[i].text != _notifications[i].text) {
          notifsChanged = true;
          break;
        }
      }
    }

    if (!statusChanged && !notifsChanged) return;

    setState(() {
      _status = st;
      _notifications = notifs;
      _liveData = LiveTileData(
        temperatureC: _liveData.temperatureC,
        weatherCondition: _liveData.weatherCondition,
        weatherCity: _liveData.weatherCity,
        headlineTitle: _liveData.headlineTitle,
        headlineSource: _liveData.headlineSource,
        nextAlarm: _liveData.nextAlarm,
        batteryLevel: st.batteryLevel,
        isCharging: st.isCharging,
        nowPlayingTitle: _liveData.nowPlayingTitle,
        nowPlayingArtist: _liveData.nowPlayingArtist,
        nowPlayingActive: _liveData.nowPlayingActive,
        nowPlayingPosition: _liveData.nowPlayingPosition,
        nowPlayingDuration: _liveData.nowPlayingDuration,
        nextTrackTitle: _liveData.nextTrackTitle,
        nextTrackArtist: _liveData.nextTrackArtist,
        notifications: notifs,
      );
    });
  }

  void _showToast(String title, [String message = '']) {
    _toastTimer?.cancel();
    setState(() => _toast = (title: title, message: message));
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _launchTile(Tile tile) {
    if (tile.packageName == 'system.settings') {
      setState(() {
        _navForward = true;
        _settingsOpen = true;
        _kbSettingsOpen = false;
        _activeTaskIdx = null;
      });
      return;
    }
    if (tile.kind == TileKind.systemApp || tile.packageName.startsWith('system.')) {
      _openSystemProgram(tile.packageName, tile.label);
    } else {
      PlatformBridge.launchApp(
        tile.packageName,
        animationScheme: widget.settings.animationsEnabled
            ? widget.settings.animationScheme
            : 'none',
      );
    }
  }

  void _launchApp(AppInfo app) {
    if (app.packageName == 'system.settings') {
      setState(() {
        _navForward = true;
        _settingsOpen = true;
        _kbSettingsOpen = false;
        _activeTaskIdx = null;
      });
      return;
    }
    if (app.isSystemApp || app.packageName.startsWith('system.')) {
      _openSystemProgram(app.packageName, app.name);
    } else {
      PlatformBridge.launchApp(
        app.packageName,
        animationScheme: widget.settings.animationsEnabled
            ? widget.settings.animationScheme
            : 'none',
      );
    }
  }

  void _openSystemProgram(String packageName, String title, {String? arg}) {
    final existing = _tasks.indexWhere((t) => t.packageName == packageName);
    if (existing >= 0 && arg == null) {
      setState(() {
        _navForward = true;
        _activeTaskIdx = existing;
        _settingsOpen = false;
        _kbSettingsOpen = false;
        _taskSwitcherOpen = false;
      });
      return;
    }

    final p = widget.settings.palette;
    final GlobalKey taskKey = GlobalKey();
    Widget page;
    switch (packageName) {
      case 'system.calculator':
        page = CalculatorApp(palette: p);
        break;
      case 'system.minesweeper':
        page = MetroMinesweeperApp(palette: p);
        break;
      case 'system.solitaire':
        page = MetroSolitaireApp(palette: p);
        break;
      case 'system.weather':
        page = WeatherApp(
          palette: p,
          onWeatherUpdated: (snap) {
            if (!mounted) return;
            setState(() {
              _liveData = LiveTileData(
                temperatureC: snap.tempC,
                weatherCondition: snap.condition,
                weatherCity: snap.city,
                headlineTitle: _liveData.headlineTitle,
                headlineSource: _liveData.headlineSource,
                nextAlarm: _liveData.nextAlarm,
                batteryLevel: _liveData.batteryLevel,
                isCharging: _liveData.isCharging,
                nowPlayingTitle: _liveData.nowPlayingTitle,
                nowPlayingArtist: _liveData.nowPlayingArtist,
                nowPlayingActive: _liveData.nowPlayingActive,
                nowPlayingPosition: _liveData.nowPlayingPosition,
                nowPlayingDuration: _liveData.nowPlayingDuration,
                nextTrackTitle: _liveData.nextTrackTitle,
                nextTrackArtist: _liveData.nextTrackArtist,
                notifications: _liveData.notifications,
              );
            });
          },
        );
        break;
      case 'system.news':
        page = NewsApp(
          palette: p,
          settings: widget.settings,
          onOpenUrl: (url) => _openSystemProgram('system.ie', 'Internet Explorer', arg: url),
          onTopHeadline: (art) {
            if (!mounted) return;
            setState(() {
              _liveData = LiveTileData(
                temperatureC: _liveData.temperatureC,
                weatherCondition: _liveData.weatherCondition,
                weatherCity: _liveData.weatherCity,
                headlineTitle: art.title,
                headlineSource: art.outlet,
                nextAlarm: _liveData.nextAlarm,
                batteryLevel: _liveData.batteryLevel,
                isCharging: _liveData.isCharging,
                nowPlayingTitle: _liveData.nowPlayingTitle,
                nowPlayingArtist: _liveData.nowPlayingArtist,
                nowPlayingActive: _liveData.nowPlayingActive,
                nowPlayingPosition: _liveData.nowPlayingPosition,
                nowPlayingDuration: _liveData.nowPlayingDuration,
                nextTrackTitle: _liveData.nextTrackTitle,
                nextTrackArtist: _liveData.nextTrackArtist,
                notifications: _liveData.notifications,
              );
            });
          },
        );
        break;
      case 'system.alarms':
        page = AlarmsApp(
          palette: p,
          onNextAlarmChanged: (next) {
            if (!mounted) return;
            setState(() {
              _liveData = LiveTileData(
                temperatureC: _liveData.temperatureC,
                weatherCondition: _liveData.weatherCondition,
                weatherCity: _liveData.weatherCity,
                headlineTitle: _liveData.headlineTitle,
                headlineSource: _liveData.headlineSource,
                nextAlarm: next,
                batteryLevel: _liveData.batteryLevel,
                isCharging: _liveData.isCharging,
                nowPlayingTitle: _liveData.nowPlayingTitle,
                nowPlayingArtist: _liveData.nowPlayingArtist,
                nowPlayingActive: _liveData.nowPlayingActive,
                nowPlayingPosition: _liveData.nowPlayingPosition,
                nowPlayingDuration: _liveData.nowPlayingDuration,
                nextTrackTitle: _liveData.nextTrackTitle,
                nextTrackArtist: _liveData.nextTrackArtist,
                notifications: _liveData.notifications,
              );
            });
          },
        );
        break;
      case 'system.notepad':
        page = MetroNotepadApp(palette: p);
        break;
      case 'system.files':
        page = MetroFilesApp(key: taskKey, palette: p);
        break;
      case 'system.people':
        page = PeopleApp(
          palette: p,
          onCallNumber: (num) => _openSystemProgram('system.phone', 'Phone', arg: num),
          onTextNumber: (num) => _openSystemProgram('system.messaging', 'Messaging', arg: num),
        );
        break;
      case 'system.phone':
        page = PhoneApp(palette: p, initialNumber: arg);
        break;
      case 'system.messaging':
        page = MessagingApp(palette: p, initialRecipient: arg);
        break;
      case 'system.zune':
        page = ZuneApp(
          key: taskKey,
          palette: p,
          onPlaybackChanged: (t, a, playing) {
            if (!mounted) return;
            setState(() {
              _liveData = LiveTileData(
                temperatureC: _liveData.temperatureC,
                weatherCondition: _liveData.weatherCondition,
                weatherCity: _liveData.weatherCity,
                headlineTitle: _liveData.headlineTitle,
                headlineSource: _liveData.headlineSource,
                nextAlarm: _liveData.nextAlarm,
                batteryLevel: _liveData.batteryLevel,
                isCharging: _liveData.isCharging,
                nowPlayingTitle: t,
                nowPlayingArtist: a,
                nowPlayingActive: playing,
                notifications: _liveData.notifications,
              );
            });
          },
        );
        break;
      case 'system.ie':
        page = MetroIEApp(key: taskKey, palette: p, initialUrl: arg);
        break;
      case 'system.battery':
        page = BatteryApp(palette: p, status: _status);
        break;
      case 'system.cortana':
        page = CortanaApp(
          palette: p,
          onOpenAppByName: (name) {
            final match = _apps.where((a) => a.name.toLowerCase().contains(name.toLowerCase())).firstOrNull;
            if (match != null) _launchApp(match);
          },
          onSearchWeb: (q) => _openSystemProgram(
            'system.ie',
            'Internet Explorer',
            arg: 'https://duckduckgo.com/?q=${Uri.encodeComponent(q)}',
          ),
        );
        break;
      case 'system.welcome':
      default:
        page = WelcomeApp(
          palette: p,
          isFirstRun: !widget.settings.onboardingCompleted,
          onCompleteSetup: _completeFirstRunSetup,
          onOpenUrl: (url) => _openSystemProgram(
            'system.ie',
            'Internet Explorer',
            arg: url,
          ),
        );
        break;
    }

    setState(() {
      _navForward = true;
      if (_kbSettingsOpen) {
        _navHistory.add('kbSettings');
      } else if (_settingsOpen) {
        _navHistory.add('settings');
      } else if (_activeTaskIdx != null && _activeTaskIdx != existing) {
        final prevIdx = (existing >= 0 && _activeTaskIdx! > existing)
            ? _activeTaskIdx! - 1
            : _activeTaskIdx!;
        _navHistory.add('task:$prevIdx');
      }
      if (existing >= 0) _tasks.removeAt(existing);
      _tasks.add(_OpenTask(packageName, title, page, backKey: taskKey));
      _activeTaskIdx = _tasks.length - 1;
      _settingsOpen = false;
      _kbSettingsOpen = false;
      _taskSwitcherOpen = false;
    });
  }

  void _handleBack() {
    if (_inputDialog != null) {
      setState(() => _inputDialog = null);
      return;
    }
    if (_colorPicker != null) {
      setState(() => _colorPicker = null);
      return;
    }
    if (_iconPicker != null) {
      setState(() => _iconPicker = null);
      return;
    }
    if (_contextMenu != null) {
      setState(() => _contextMenu = null);
      return;
    }
    if (_actionCenterOpen) {
      setState(() => _actionCenterOpen = false);
      return;
    }
    if (_taskSwitcherOpen) {
      setState(() => _taskSwitcherOpen = false);
      return;
    }
    if (_kbSettingsOpen) {
      setState(() {
        _navForward = false;
        _kbSettingsOpen = false;
      });
      return;
    }
    if (_settingsOpen) {
      if (_settingsKey.currentState?.handleBack() == true) return;
      setState(() {
        _navForward = false;
        _settingsOpen = false;
      });
      return;
    }
    if (_activeTaskIdx != null) {
      final state = _tasks[_activeTaskIdx!].backKey?.currentState;
      if (state is MetroBackHandler && (state as MetroBackHandler).handleBack()) {
        return;
      }
      setState(() {
        _navForward = false;
        _activeTaskIdx = null;
        while (_navHistory.isNotEmpty) {
          final prev = _navHistory.removeLast();
          if (prev == 'kbSettings') {
            _kbSettingsOpen = true;
            break;
          } else if (prev == 'settings') {
            _settingsOpen = true;
            break;
          } else if (prev.startsWith('task:')) {
            final idx = int.tryParse(prev.substring(5));
            if (idx != null && idx >= 0 && idx < _tasks.length) {
              _activeTaskIdx = idx;
              break;
            }
          }
        }
      });
      return;
    }
    if (_startKey.currentState?.isEditMode == true) {
      _startKey.currentState?.exitEditMode();
      return;
    }
    if (_startKey.currentState?.isFolderOpen == true) {
      _startKey.currentState?.closeFolder();
      return;
    }
    if (_appListKey.currentState?.hasOverlay == true) {
      _appListKey.currentState?.closeOverlays();
      return;
    }
    if (_pageCtrl.hasClients && (_pageCtrl.page ?? 0) > 0.5) {
      _pageCtrl.animateToPage(0, duration: const Duration(milliseconds: 240), curve: Curves.easeOutCubic);
    }
  }

  double _swipeHomeDy = 0;

  void _openAppListSearch() {
    setState(() {
      _contextMenu = null;
      _colorPicker = null;
      _iconPicker = null;
      _inputDialog = null;
      _actionCenterOpen = false;
      _taskSwitcherOpen = false;
      _kbSettingsOpen = false;
      _settingsOpen = false;
      _activeTaskIdx = null;
    });
    _startKey.currentState?.exitEditMode();
    _startKey.currentState?.closeFolder();
    if (_pageCtrl.hasClients) {
      _pageCtrl.animateToPage(
        1,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _appListKey.currentState?.focusSearch();
    });
  }

  void _handleStart() {
    setState(() {
      _navForward = false;
      _contextMenu = null;
      _colorPicker = null;
      _iconPicker = null;
      _inputDialog = null;
      _actionCenterOpen = false;
      _taskSwitcherOpen = false;
      _kbSettingsOpen = false;
      _settingsOpen = false;
      _activeTaskIdx = null;
      _navHistory.clear();
    });
    _startKey.currentState?.exitEditMode();
    _startKey.currentState?.closeFolder();
    if (_pageCtrl.hasClients) {
      _pageCtrl.animateToPage(0, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
    }
    _startKey.currentState?.scrollToTop();
  }

  Widget _buildActiveSurface(WP81Settings s, WP81Palette p) {
    if (_kbSettingsOpen) {
      return KeyedSubtree(
        key: const ValueKey('surface:kbSettings'),
        child: KeyboardSettingsPage(
          settings: s,
          palette: p,
          onBack: () => setState(() {
            _navForward = false;
            _kbSettingsOpen = false;
          }),
        ),
      );
    }
    if (_settingsOpen) {
      return KeyedSubtree(
        key: const ValueKey('surface:settings'),
        child: WP81SettingsView(
          key: _settingsKey,
          settings: s,
          palette: p,
          onOpenWelcome: () => _openSystemProgram('system.welcome', 'Welcome'),
          onOpenKeyboardSettings: () => setState(() {
            _navForward = true;
            _kbSettingsOpen = true;
          }),
          onToast: (msg) => _showToast('Settings', msg),
        ),
      );
    }
    if (_activeTaskIdx != null && _activeTaskIdx! < _tasks.length) {
      final task = _tasks[_activeTaskIdx!];
      return KeyedSubtree(
        key: ValueKey('surface:task:${task.packageName}'),
        child: task.page,
      );
    }
    return KeyedSubtree(
      key: const ValueKey('surface:home'),
      child: PageView(
        key: const PageStorageKey('wp81_home_pager'),
        controller: _pageCtrl,
        allowImplicitScrolling: true,
        physics: _editingTile != null
            ? const NeverScrollableScrollPhysics()
            : const PageScrollPhysics(parent: ClampingScrollPhysics()),
        onPageChanged: (page) {
          if (page == 1 && s.appListSearchFocus) {
            _appListKey.currentState?.focusSearch();
          }
        },
        children: [
          RepaintBoundary(
            child: StartScreenView(
              key: _startKey,
              settings: s,
              palette: p,
              apps: _apps,
              liveData: _liveData,
              onLaunchTile: _launchTile,
              onOpenAppList: () => _pageCtrl.animateToPage(
                1,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
              ),
              onSwipeDownAtTop: () {
                if (s.actionCenterEnabled) {
                  setState(() => _actionCenterOpen = true);
                } else {
                  PlatformBridge.expandSystemShade();
                }
              },
              onSwipeUpAtBottom: () {
                _pageCtrl.animateToPage(
                  1,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                );
                _appListKey.currentState?.focusSearch();
              },
              onEditingTileChanged: (t) => setState(() => _editingTile = t),
              onMediaPrev: MusicPlayerService.instance.prev,
              onMediaPlayPause: MusicPlayerService.instance.togglePlayPause,
              onMediaNext: MusicPlayerService.instance.next,
              onMediaSeek: MusicPlayerService.instance.seek,
              onRenameFolder: (folder) {
                setState(() {
                  _inputDialog = (
                    title: 'rename folder',
                    initial: folder.label,
                    onConfirm: (v) {
                      if (v.trim().isNotEmpty) {
                        folder.label = v.trim();
                        s.updateTiles(s.tiles);
                      }
                      setState(() => _inputDialog = null);
                    },
                  );
                });
              },
            ),
          ),
          RepaintBoundary(
            child: AppListView(
              key: _appListKey,
              settings: s,
              palette: p,
              apps: _apps,
              onLaunchApp: _launchApp,
              onLongPressApp: _openAppContextMenu,
              onSearchWeb: (q) => _openSystemProgram(
                'system.ie',
                'Internet Explorer',
                arg: 'https://duckduckgo.com/?q=${Uri.encodeComponent(q)}',
              ),
              onBackToStart: () => _pageCtrl.animateToPage(
                0,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openAppContextMenu(AppInfo app) {
    final p = widget.settings;
    final isPinned = p.tiles.any((t) => t.packageName == app.packageName);
    final isHidden = p.hiddenApps.contains(app.packageName);

    setState(() {
      _contextMenu = (
        title: app.name,
        items: [
          if (!isPinned)
            WP81MenuItem('pin to start', () => p.pinApp(app)),
          WP81MenuItem(isHidden ? 'unhide' : 'hide', () => p.toggleHiddenApp(app.packageName)),
          WP81MenuItem('rename', () {
            setState(() {
              _inputDialog = (
                title: 'rename ${app.name}',
                initial: p.customNames[app.packageName] ?? app.name,
                onConfirm: (v) {
                  p.setCustomName(app.packageName, v);
                  setState(() => _inputDialog = null);
                },
              );
            });
          }),
          if (!app.isSystemApp) ...[
            WP81MenuItem('app info', () => PlatformBridge.openAppInfo(app.packageName)),
            WP81MenuItem('uninstall', () => PlatformBridge.uninstallApp(app.packageName)),
          ],
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.settings.palette;
    final s = widget.settings;
    final inBuiltInApp =
        (_activeTaskIdx != null && _activeTaskIdx! < _tasks.length) ||
            _settingsOpen ||
            _kbSettingsOpen;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: p.background,
        body: SafeArea(
          top: !s.fullscreen,
          bottom: !s.fullscreen,
          child: Stack(
            children: [
              Column(
                children: [
                  // Top Status Bar
                  if (!s.hideStatusBar)
                    WP81StatusBar(
                      palette: p,
                      status: _status,
                      notifications: _notifications,
                      expanded: _actionCenterOpen,
                      onPullDown: () {
                        if (_editingTile != null) return;
                        if (s.actionCenterEnabled) {
                          setState(() => _actionCenterOpen = true);
                        } else {
                          PlatformBridge.expandSystemShade();
                        }
                      },
                      onPushUp: () => setState(() => _actionCenterOpen = false),
                    ),

                  // Main Content Area
                  Expanded(
                    child: Stack(
                      children: [
                        MetroPageTransition(
                          enabled: s.animationsEnabled,
                          scheme: MetroAnimationScheme.fromString(s.animationScheme),
                          durationMs: s.animationDurationMs,
                          forward: _navForward,
                          child: _buildActiveSurface(s, p),
                        ),

                        // Bottom-edge swipe-up home gesture in inbuilt apps & settings
                        if (inBuiltInApp)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: 28,
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onVerticalDragStart: (_) => _swipeHomeDy = 0,
                              onVerticalDragUpdate: (d) =>
                                  _swipeHomeDy += d.delta.dy,
                              onVerticalDragEnd: (d) {
                                final v = d.primaryVelocity ?? 0;
                                if (_swipeHomeDy < -32 || v < -250) {
                                  _handleStart();
                                }
                                _swipeHomeDy = 0;
                              },
                            ),
                          ),

                        // Task Switcher (Hold Back)
                        if (_taskSwitcherOpen)
                          Positioned.fill(child: _buildTaskSwitcher(p)),

                        // Secondary App Bar when editing a tile
                        if (_editingTile != null)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: MetroAppBar(
                              palette: p,
                              primary: [
                                MetroCommand(
                                  label: 'colour',
                                  icon: Icons.palette_outlined,
                                  onTap: () {
                                    final t = _editingTile!;
                                    setState(() {
                                      _colorPicker = (
                                        current: t.customColor != null ? Color(t.customColor!) : null,
                                        onPicked: (c) {
                                          t.customColor = c?.value;
                                          s.updateTiles(s.tiles);
                                        },
                                      );
                                    });
                                  },
                                ),
                                MetroCommand(
                                  label: 'icon',
                                  icon: Icons.apps,
                                  onTap: () {
                                    final t = _editingTile!;
                                    setState(() {
                                      _iconPicker = (asset) {
                                        t.customIconAsset = asset;
                                        s.updateTiles(s.tiles);
                                      };
                                    });
                                  },
                                ),
                                MetroCommand(
                                  label: 'rename',
                                  icon: Icons.edit_outlined,
                                  onTap: () {
                                    final t = _editingTile!;
                                    setState(() {
                                      _inputDialog = (
                                        title: 'rename tile',
                                        initial: t.label,
                                        onConfirm: (v) {
                                          if (v.trim().isNotEmpty) {
                                            t.label = v.trim();
                                            s.updateTiles(s.tiles);
                                          }
                                          setState(() => _inputDialog = null);
                                        },
                                      );
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Bottom 3 Capacitive Keys (hidden when inbuilt apps are open)
                  if (!s.hideNavBar && !inBuiltInApp)
                    WP81NavBar(
                      palette: p,
                      accented: s.accentNavBar,
                      onBack: _handleBack,
                      onBackLongPress: () => setState(() => _taskSwitcherOpen = !_taskSwitcherOpen),
                      onStart: _handleStart,
                      onStartLongPress: () {
                        setState(() {
                          _contextMenu = (
                            title: 'windows phone',
                            items: [
                              WP81MenuItem('settings', () => setState(() => _settingsOpen = true)),
                              WP81MenuItem('refresh app list', () {
                                _refreshApps();
                                _showToast('App list', 'Refreshed installed apps');
                              }),
                              WP81MenuItem('about', () => _openSystemProgram('system.welcome', 'Welcome')),
                            ],
                          );
                        });
                      },
                      onSearch: _openAppListSearch,
                      onSearchLongPress: _openAppListSearch,
                    ),
                ],
              ),

              // Action Center Overlay (below status bar)
              if (_actionCenterOpen)
                Positioned(
                  left: 0,
                  right: 0,
                  top: s.hideStatusBar ? 0 : WP81StatusBar.expandedHeightDp,
                  bottom: 0,
                  child: WP81ActionCenter(
                    palette: p,
                    status: _status,
                    notifications: _notifications,
                    nowPlayingTitle: _liveData.nowPlayingTitle,
                    nowPlayingArtist: _liveData.nowPlayingArtist,
                    nowPlayingActive: _liveData.nowPlayingActive,
                    onMediaPrev: MusicPlayerService.instance.prev,
                    onMediaPlayPause: MusicPlayerService.instance.togglePlayPause,
                    onMediaNext: MusicPlayerService.instance.next,
                    showQuickActions: !s.hideQuickActionBar,
                    onOpenNotification: (n) {
                      setState(() => _actionCenterOpen = false);
                      PlatformBridge.launchApp(n.packageName);
                    },
                    onDismissNotification: (n) => PlatformBridge.dismissNotification(n.key),
                    onClearAll: PlatformBridge.clearAllNotifications,
                    onAllSettings: () => setState(() => _settingsOpen = true),
                    onClose: () => setState(() => _actionCenterOpen = false),
                  ),
                ),

              // Fullscreen Overlays
              if (_contextMenu != null)
                Positioned.fill(
                  child: WP81ContextMenu(
                    palette: p,
                    title: _contextMenu!.title,
                    items: _contextMenu!.items,
                    onDismiss: () => setState(() => _contextMenu = null),
                  ),
                ),

              if (_colorPicker != null)
                Positioned.fill(
                  child: WP81ColorPicker(
                    palette: p,
                    selectedColor: _colorPicker!.current,
                    onPicked: _colorPicker!.onPicked,
                    onDismiss: () => setState(() => _colorPicker = null),
                  ),
                ),

              if (_iconPicker != null)
                Positioned.fill(
                  child: WP81IconPicker(
                    palette: p,
                    onPicked: _iconPicker!,
                    onDismiss: () => setState(() => _iconPicker = null),
                  ),
                ),

              if (_inputDialog != null)
                Positioned.fill(
                  child: WP81InputDialog(
                    palette: p,
                    title: _inputDialog!.title,
                    initialValue: _inputDialog!.initial,
                    onConfirm: _inputDialog!.onConfirm,
                    onCancel: () => setState(() => _inputDialog = null),
                  ),
                ),

              if (_toast != null)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: WP81Toast(
                    palette: p,
                    title: _toast!.title,
                    message: _toast!.message,
                    onTap: () => setState(() => _toast = null),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTaskSwitcher(WP81Palette p) {
    return Container(
      color: p.background.withValues(alpha: 0.94),
      padding: const EdgeInsets.all(20),
      child: _tasks.isEmpty
          ? Center(
              child: Text(
                'no open apps',
                style: TextStyle(fontFamily: 'SegoeUI', fontSize: 22, fontWeight: FontWeight.w300, color: p.foregroundSubtle),
              ),
            )
          : ListView.builder(
              scrollDirection: Axis.horizontal,
              cacheExtent: MetroScrollBehavior.defaultCacheExtent,
              itemCount: _tasks.length,
              itemBuilder: (_, idx) {
                final t = _tasks[idx];
                return GestureDetector(
                  onTap: () => setState(() {
                    _activeTaskIdx = idx;
                    _taskSwitcherOpen = false;
                  }),
                  child: Container(
                    width: 220,
                    margin: const EdgeInsets.only(right: 16, top: 24, bottom: 24),
                    decoration: BoxDecoration(
                      color: p.chrome,
                      border: Border.all(color: p.accent, width: 2),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(left: 12),
                                child: Text(
                                  t.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: p.onChrome, fontSize: 16),
                                ),
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.close, color: p.onChrome),
                              onPressed: () {
                                setState(() {
                                  _tasks.removeAt(idx);
                                  if (_activeTaskIdx == idx) _activeTaskIdx = null;
                                  if (_tasks.isEmpty) _taskSwitcherOpen = false;
                                });
                              },
                            ),
                          ],
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              t.title[0].toUpperCase(),
                              style: TextStyle(fontSize: 64, fontWeight: FontWeight.w300, color: p.accent),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
