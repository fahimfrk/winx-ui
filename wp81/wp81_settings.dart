import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_info.dart';
import 'wp81_palette.dart';

/// Everything the Windows Phone 8.1 shell remembers.
class WP81Settings extends ChangeNotifier {
  static const String keyAccent = 'wp81_accent';
  static const String keyDark = 'wp81_background_dark';
  static const String keyStartBackground = 'wp81_start_background';
  static const String keyStartBackgroundFocusX =
      'wp81_start_background_focus_x';
  static const String keyStartBackgroundBlur = 'wp81_start_background_blur';
  static const String keyIconColorTiles = 'wp81_icon_color_tiles';
  static const String keyTransparentTiles = 'wp81_transparent_tiles';
  static const String keyTransparentTileBorder = 'wp81_transparent_tile_border';
  static const String keyTransparentTileBorderBlur =
      'wp81_transparent_tile_border_blur';
  static const String keyDimAllTiles = 'wp81_dim_all_tiles';
  static const String keyDimAmount = 'wp81_dim_amount';
  static const String keyRoundedTiles = 'wp81_rounded_tiles';
  static const String keyTileCornerRadius = 'wp81_tile_corner_radius';
  static const String keyTileCounts = 'wp81_tile_counts';
  static const String keyColumns = 'wp81_columns';
  static const String keyOpenLinksInIe = 'wp81_open_links_in_ie';
  static const String keyAccentNavBar = 'wp81_accent_nav_bar';
  static const String keyHideNavBar = 'wp81_hide_nav_bar';
  static const String keyHideStatusBar = 'wp81_hide_status_bar';
  static const String keyBarsDefaultOffMigrated = 'wp81_bars_default_v2';
  static const String keyHideQuickActionBar = 'wp81_hide_quick_action_bar';
  static const String keyFullscreen = 'wp81_fullscreen';
  static const String keyActionCenter = 'wp81_action_center';
  static const String keyAnimationsEnabled = 'wp81_animations_enabled';
  static const String keyAnimationScheme = 'wp81_animation_scheme';
  static const String keyAnimationDurationMs = 'wp81_animation_duration_ms';
  static const String keyEnabledBuiltInApps = 'wp81_enabled_builtin_apps';
  static const String keyHiddenTiles = 'wp81_hidden_tiles';
  static const String keyHiddenApps = 'wp81_hidden_apps';
  static const String keyIconPack = 'wp81_icon_pack';
  static const String keyIconPackTiles = 'wp81_icon_pack_tiles';
  static const String keyAppListSearchFocus = 'wp81_applist_search_focus';
  static const String keyAppListGridView = 'wp81_applist_grid_view';
  static const String keyAppListShowLetterHeaders =
      'wp81_applist_letter_headers';
  static const String keyAppListGridColumns = 'wp81_applist_grid_columns';
  static const String keyAppListShowIcons = 'wp81_applist_show_icons';
  static const String keyAppListTransparentBg = 'wp81_applist_transparent_bg';
  static const String keyAppListBgTransparency =
      'wp81_applist_bg_transparency';
  static const String keyPlainAppIcons = 'wp81_plain_app_icons';
  static const String keyOnboardingCompleted = 'wp81_onboarding_completed';
  static const String keyPhotoTileVideos = 'wp81_photo_tile_videos';
  static const String keyTilesJson = 'wp81_tiles_json';
  static const String keyFoldersJson = 'wp81_folders_json';
  static const String keyCustomNamesJson = 'wp81_custom_names_json';
  static const String keyNewsFeeds = 'wp81_news_feeds';
  static const String keyKbLayout = 'wp81_kb_layout';
  static const String keyKbHaptics = 'wp81_kb_haptics';
  static const String keyKbSounds = 'wp81_kb_sounds';
  static const String keyKbAutocorrect = 'wp81_kb_autocorrect';
  static const String keyKbGiphyKey = 'wp81_kb_giphy_key';
  static const String keyKbHeight = 'wp81_kb_height';

  SharedPreferences? _prefs;

  Color _accent = WP81Palette.defaultAccent;
  bool _isDark = true;
  String? _startBackground;
  double _startBackgroundFocusX = 0.5;
  double _startBackgroundBlur = 0.0;
  bool _iconColorTiles = false;
  bool _transparentTiles = false;
  bool _transparentTileBorder = true;
  double _transparentTileBorderBlur = 0.55;
  bool _dimAllTiles = false;
  double _dimAmount = 0.25;
  bool _roundedTiles = false;
  double _tileCornerRadius = 12.0;
  bool _tileCounts = true;
  int _columns = 4;
  bool _openLinksInIe = true;
  bool _accentNavBar = false;
  bool _hideNavBar = false;
  bool _hideStatusBar = true;
  bool _hideQuickActionBar = false;
  bool _fullscreen = false;
  bool _actionCenterEnabled = true;
  bool _animationsEnabled = true;
  String _animationScheme = 'win10';
  int _animationDurationMs = 420;
  static const Set<String> _defaultEnabledBuiltInApps = {
    'system.settings',
    'system.alarms',
    'system.files',
    'system.zune',
  };

  Set<String> _enabledBuiltInApps = Set.from(_defaultEnabledBuiltInApps);
  Set<String> _hiddenTiles = {};
  Set<String> _hiddenApps = {};
  String? _iconPack;
  bool _iconPackOnTiles = false;
  bool _appListSearchFocus = false;
  bool _appListGridView = false;
  bool _appListShowLetterHeaders = true;
  int _appListGridColumns = 4;
  bool _appListShowIcons = true;
  bool _appListTransparentBg = false;
  double _appListBgTransparency = 0.35;
  bool _plainAppIcons = false;
  bool _onboardingCompleted = true;
  bool _photoTileVideos = false;
  List<Tile> _tiles = [];
  Map<String, List<Tile>> _folders = {};
  Map<String, String> _customNames = {};
  Set<String> _newsFeeds = {
    'bbc',
    'guardian',
    'npr',
    'aljazeera',
    'verge',
    'arstechnica',
  };

  // Keyboard settings
  String _kbLayout = 'en';
  bool _kbHaptics = true;
  bool _kbSounds = false;
  bool _kbAutocorrect = true;
  String _kbGiphyKey = '';
  double _kbHeightScale = 1.0;

  WP81Palette get palette => WP81Palette.of(_accent, _isDark);
  Color get accent => _accent;
  bool get isDark => _isDark;
  String? get startBackground => _startBackground;
  double get startBackgroundFocusX => _startBackgroundFocusX;
  double get startBackgroundBlur => _startBackgroundBlur;
  bool get iconColorTiles => _iconColorTiles;
  bool get transparentTiles => _transparentTiles;
  bool get transparentTileBorder => _transparentTileBorder;
  double get transparentTileBorderBlur => _transparentTileBorderBlur;
  bool get dimAllTiles => _dimAllTiles;
  double get dimAmount => _dimAmount;
  bool get roundedTiles => _roundedTiles;
  double get tileCornerRadius => _tileCornerRadius;
  bool get tileCounts => _tileCounts;
  int get columns => _columns;
  bool get openLinksInIe => _openLinksInIe;
  bool get accentNavBar => _accentNavBar;
  bool get hideNavBar => _hideNavBar;
  bool get hideStatusBar => _hideStatusBar;
  bool get hideQuickActionBar => _hideQuickActionBar;
  bool get fullscreen => _fullscreen;
  bool get actionCenterEnabled => _actionCenterEnabled;
  bool get animationsEnabled => _animationsEnabled;
  String get animationScheme => _animationScheme;
  int get animationDurationMs => _animationDurationMs;
  Set<String> get enabledBuiltInApps => Set.unmodifiable(_enabledBuiltInApps);
  bool isBuiltInAppEnabled(String packageName) =>
      packageName == 'system.settings' ||
      _enabledBuiltInApps.contains(packageName);
  Set<String> get hiddenTiles => Set.unmodifiable(_hiddenTiles);
  Set<String> get hiddenApps => Set.unmodifiable(_hiddenApps);
  String? get iconPack => _iconPack;
  bool get iconPackOnTiles => _iconPackOnTiles;
  bool get appListSearchFocus => _appListSearchFocus;
  bool get appListGridView => _appListGridView;
  bool get appListShowLetterHeaders => _appListShowLetterHeaders;
  int get appListGridColumns => _appListGridColumns;
  bool get appListShowIcons => _appListShowIcons;
  bool get appListTransparentBg => _appListTransparentBg;
  double get appListBgTransparency => _appListBgTransparency;
  bool get plainAppIcons => _plainAppIcons;
  bool get onboardingCompleted => _onboardingCompleted;
  bool get photoTileVideos => _photoTileVideos;
  List<Tile> get tiles => _tiles;
  Map<String, List<Tile>> get folders => _folders;
  Map<String, String> get customNames => _customNames;
  Set<String> get newsFeeds => Set.unmodifiable(_newsFeeds);

  String get kbLayout => _kbLayout;
  bool get kbHaptics => _kbHaptics;
  bool get kbSounds => _kbSounds;
  bool get kbAutocorrect => _kbAutocorrect;
  String get kbGiphyKey => _kbGiphyKey;
  double get kbHeightScale => _kbHeightScale;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final p = _prefs!;
    _accent = Color(p.getInt(keyAccent) ?? WP81Palette.defaultAccent.value);
    _isDark = p.getBool(keyDark) ?? true;
    _startBackground = p.getString(keyStartBackground);
    _startBackgroundFocusX = p.getDouble(keyStartBackgroundFocusX) ?? 0.5;
    _startBackgroundBlur = p.getDouble(keyStartBackgroundBlur) ?? 0.0;
    _iconColorTiles = p.getBool(keyIconColorTiles) ?? false;
    _transparentTiles = p.getBool(keyTransparentTiles) ?? false;
    _transparentTileBorder = p.getBool(keyTransparentTileBorder) ?? true;
    _transparentTileBorderBlur =
        p.getDouble(keyTransparentTileBorderBlur) ?? 0.55;
    _dimAllTiles = p.getBool(keyDimAllTiles) ?? false;
    _dimAmount = p.getDouble(keyDimAmount) ?? 0.25;
    _roundedTiles = p.getBool(keyRoundedTiles) ?? false;
    _tileCornerRadius =
        (p.getDouble(keyTileCornerRadius) ?? 12.0).clamp(4.0, 28.0);
    _tileCounts = p.getBool(keyTileCounts) ?? true;
    _columns = (p.getInt(keyColumns) ?? 4).clamp(3, 12);
    _openLinksInIe = p.getBool(keyOpenLinksInIe) ?? true;
    _accentNavBar = p.getBool(keyAccentNavBar) ?? false;
    if (!(p.getBool(keyBarsDefaultOffMigrated) ?? false)) {
      _hideNavBar = false;
      _hideStatusBar = true;
      await p.setBool(keyHideNavBar, false);
      await p.setBool(keyHideStatusBar, true);
      await p.setBool(keyBarsDefaultOffMigrated, true);
    } else {
      _hideNavBar = p.getBool(keyHideNavBar) ?? false;
      _hideStatusBar = p.getBool(keyHideStatusBar) ?? true;
    }
    _hideQuickActionBar = p.getBool(keyHideQuickActionBar) ?? false;
    _fullscreen = p.getBool(keyFullscreen) ?? false;
    _actionCenterEnabled = p.getBool(keyActionCenter) ?? true;
    _animationsEnabled = p.getBool(keyAnimationsEnabled) ?? true;
    final savedScheme = p.getString(keyAnimationScheme);
    _animationScheme = (savedScheme == 'wp81') ? 'wp81' : 'win10';
    _animationDurationMs =
        (p.getInt(keyAnimationDurationMs) ?? 420).clamp(220, 800);
    final savedBuiltIn = p.getStringList(keyEnabledBuiltInApps);
    _enabledBuiltInApps = savedBuiltIn != null
        ? savedBuiltIn.toSet()
        : Set.from(_defaultEnabledBuiltInApps);
    _enabledBuiltInApps.add('system.settings');
    _hiddenTiles = (p.getStringList(keyHiddenTiles) ?? []).toSet();
    _hiddenApps = (p.getStringList(keyHiddenApps) ?? []).toSet();
    _iconPack = p.getString(keyIconPack);
    _iconPackOnTiles = p.getBool(keyIconPackTiles) ?? false;
    _appListSearchFocus = p.getBool(keyAppListSearchFocus) ?? false;
    _appListGridView = p.getBool(keyAppListGridView) ?? false;
    _appListShowLetterHeaders = p.getBool(keyAppListShowLetterHeaders) ?? true;
    _appListGridColumns = (p.getInt(keyAppListGridColumns) ?? 4).clamp(3, 6);
    _appListShowIcons = p.getBool(keyAppListShowIcons) ?? true;
    _appListTransparentBg = p.getBool(keyAppListTransparentBg) ?? false;
    _appListBgTransparency =
        (p.getDouble(keyAppListBgTransparency) ?? 0.35).clamp(0.0, 1.0);
    _plainAppIcons = p.getBool(keyPlainAppIcons) ?? false;
    _onboardingCompleted = p.getBool(keyOnboardingCompleted) ?? false;
    _photoTileVideos = p.getBool(keyPhotoTileVideos) ?? false;

    final savedFeeds = p.getStringList(keyNewsFeeds);
    if (savedFeeds != null && savedFeeds.isNotEmpty) {
      _newsFeeds = savedFeeds.toSet();
    }

    _kbLayout = p.getString(keyKbLayout) ?? 'en';
    _kbHaptics = p.getBool(keyKbHaptics) ?? true;
    _kbSounds = p.getBool(keyKbSounds) ?? false;
    _kbAutocorrect = p.getBool(keyKbAutocorrect) ?? true;
    _kbGiphyKey = p.getString(keyKbGiphyKey) ?? '';
    _kbHeightScale = p.getDouble(keyKbHeight) ?? 1.0;

    final namesStr = p.getString(keyCustomNamesJson);
    if (namesStr != null) {
      final decoded = jsonDecode(namesStr) as Map<String, dynamic>;
      _customNames = decoded.map((k, v) => MapEntry(k, v.toString()));
    }

    final foldersStr = p.getString(keyFoldersJson);
    if (foldersStr != null) {
      final decoded = jsonDecode(foldersStr) as Map<String, dynamic>;
      _folders = decoded.map((k, v) {
        final list = (v as List)
            .map((e) => Tile.fromJson(e as Map<String, dynamic>))
            .toList();
        return MapEntry(k, list);
      });
    }

    final tilesStr = p.getString(keyTilesJson);
    if (tilesStr != null) {
      final list = jsonDecode(tilesStr) as List;
      _tiles =
          list.map((e) => Tile.fromJson(e as Map<String, dynamic>)).toList();
      for (final t in _tiles) {
        if (t.packageName == 'system.settings' && t.label == 'Settings') {
          t.label = 'Launcher Configurations';
        }
      }
    } else {
      _tiles = defaultStartTiles();
      await _saveTiles();
    }
    notifyListeners();
  }

  static List<Tile> defaultStartTiles() {
    return [
      Tile(
          id: 'phone',
          label: 'Phone',
          packageName: 'system.phone',
          size: TileSize.small,
          index: 0,
          kind: TileKind.systemApp),
      Tile(
          id: 'messaging',
          label: 'Messaging',
          packageName: 'system.messaging',
          size: TileSize.small,
          index: 1,
          kind: TileKind.systemApp),
      Tile(
          id: 'people',
          label: 'People',
          packageName: 'system.people',
          size: TileSize.medium,
          index: 2,
          kind: TileKind.livePeople),
      Tile(
          id: 'iexplore',
          label: 'Internet Explorer',
          packageName: 'system.ie',
          size: TileSize.small,
          index: 3,
          kind: TileKind.systemApp),
      Tile(
          id: 'cortana',
          label: 'Cortana',
          packageName: 'system.cortana',
          size: TileSize.small,
          index: 4,
          kind: TileKind.systemApp),
      Tile(
          id: 'calendar',
          label: 'Calendar',
          packageName: 'system.calendar',
          size: TileSize.wide,
          index: 5,
          kind: TileKind.liveCalendar),
      Tile(
          id: 'weather',
          label: 'Weather',
          packageName: 'system.weather',
          size: TileSize.medium,
          index: 6,
          kind: TileKind.liveWeather),
      Tile(
          id: 'music',
          label: 'Music',
          packageName: 'system.zune',
          size: TileSize.medium,
          index: 7,
          kind: TileKind.systemApp),
      Tile(
          id: 'photos',
          label: 'Files',
          packageName: 'system.files',
          size: TileSize.wide,
          index: 8,
          kind: TileKind.livePhotos),
      Tile(
          id: 'news',
          label: 'News',
          packageName: 'system.news',
          size: TileSize.wide,
          index: 9,
          kind: TileKind.liveNews),
      Tile(
          id: 'alarms',
          label: 'Alarms',
          packageName: 'system.alarms',
          size: TileSize.medium,
          index: 10,
          kind: TileKind.liveClock),
      Tile(
          id: 'notepad',
          label: 'Notepad',
          packageName: 'system.notepad',
          size: TileSize.small,
          index: 11,
          kind: TileKind.systemApp),
      Tile(
          id: 'calculator',
          label: 'Calculator',
          packageName: 'system.calculator',
          size: TileSize.small,
          index: 12,
          kind: TileKind.systemApp),
      Tile(
          id: 'battery',
          label: 'Battery Saver',
          packageName: 'system.battery',
          size: TileSize.small,
          index: 13,
          kind: TileKind.liveBattery),
      Tile(
          id: 'minesweeper',
          label: 'Minesweeper',
          packageName: 'system.minesweeper',
          size: TileSize.small,
          index: 14,
          kind: TileKind.systemApp),
      Tile(
          id: 'solitaire',
          label: 'Solitaire',
          packageName: 'system.solitaire',
          size: TileSize.small,
          index: 15,
          kind: TileKind.systemApp),
      Tile(
          id: 'settings',
          label: 'Launcher Configurations',
          packageName: 'system.settings',
          size: TileSize.small,
          index: 16,
          kind: TileKind.systemApp),
      Tile(
          id: 'welcome',
          label: 'Welcome',
          packageName: 'system.welcome',
          size: TileSize.small,
          index: 17,
          kind: TileKind.systemApp),
    ];
  }

  Future<void> setAccent(Color color) async {
    _accent = color;
    await _prefs?.setInt(keyAccent, color.value);
    notifyListeners();
  }

  Future<void> setDark(bool dark) async {
    _isDark = dark;
    await _prefs?.setBool(keyDark, dark);
    notifyListeners();
  }

  Future<void> setStartBackground(String? path) async {
    _startBackground = path;
    if (path == null) {
      await _prefs?.remove(keyStartBackground);
    } else {
      await _prefs?.setString(keyStartBackground, path);
    }
    notifyListeners();
  }

  Future<void> setStartBackgroundBlur(double value) async {
    _startBackgroundBlur = value.clamp(0.0, 1.0);
    await _prefs?.setDouble(keyStartBackgroundBlur, _startBackgroundBlur);
    notifyListeners();
  }

  Future<void> setIconColorTiles(bool value) async {
    _iconColorTiles = value;
    await _prefs?.setBool(keyIconColorTiles, value);
    notifyListeners();
  }

  Future<void> setTransparentTiles(bool value) async {
    _transparentTiles = value;
    await _prefs?.setBool(keyTransparentTiles, value);
    notifyListeners();
  }

  Future<void> setTransparentTileBorder(bool value) async {
    _transparentTileBorder = value;
    await _prefs?.setBool(keyTransparentTileBorder, value);
    notifyListeners();
  }

  Future<void> setTransparentTileBorderBlur(double value) async {
    _transparentTileBorderBlur = value.clamp(0.0, 1.0);
    await _prefs?.setDouble(
        keyTransparentTileBorderBlur, _transparentTileBorderBlur);
    notifyListeners();
  }

  Future<void> setDimAllTiles(bool value) async {
    _dimAllTiles = value;
    await _prefs?.setBool(keyDimAllTiles, value);
    notifyListeners();
  }

  Future<void> setDimAmount(double value) async {
    _dimAmount = value.clamp(0.0, 0.85);
    await _prefs?.setDouble(keyDimAmount, _dimAmount);
    notifyListeners();
  }

  Future<void> setRoundedTiles(bool value) async {
    _roundedTiles = value;
    await _prefs?.setBool(keyRoundedTiles, value);
    notifyListeners();
  }

  Future<void> setTileCornerRadius(double value) async {
    _tileCornerRadius = value.clamp(4.0, 28.0);
    await _prefs?.setDouble(keyTileCornerRadius, _tileCornerRadius);
    notifyListeners();
  }

  Future<void> setTileCounts(bool value) async {
    _tileCounts = value;
    await _prefs?.setBool(keyTileCounts, value);
    notifyListeners();
  }

  Future<void> setColumns(int value) async {
    _columns = value.clamp(3, 12);
    await _prefs?.setInt(keyColumns, _columns);
    notifyListeners();
  }

  Future<void> setOpenLinksInIe(bool value) async {
    _openLinksInIe = value;
    await _prefs?.setBool(keyOpenLinksInIe, value);
    notifyListeners();
  }

  Future<void> setAccentNavBar(bool value) async {
    _accentNavBar = value;
    await _prefs?.setBool(keyAccentNavBar, value);
    notifyListeners();
  }

  Future<void> setHideNavBar(bool value) async {
    _hideNavBar = value;
    await _prefs?.setBool(keyHideNavBar, value);
    notifyListeners();
  }

  Future<void> setHideStatusBar(bool value) async {
    _hideStatusBar = value;
    await _prefs?.setBool(keyHideStatusBar, value);
    notifyListeners();
  }

  Future<void> setHideQuickActionBar(bool value) async {
    _hideQuickActionBar = value;
    await _prefs?.setBool(keyHideQuickActionBar, value);
    notifyListeners();
  }

  Future<void> setBuiltInAppEnabled(String packageName, bool enabled) async {
    if (packageName == 'system.settings' && !enabled) return;
    if (enabled) {
      _enabledBuiltInApps.add(packageName);
      _hiddenApps.add(packageName);
      final alreadyPinned = _tiles.any((t) => t.packageName == packageName) ||
          _folders.values
              .any((list) => list.any((t) => t.packageName == packageName));
      if (!alreadyPinned) {
        final def = defaultStartTiles()
            .where((t) => t.packageName == packageName)
            .firstOrNull;
        if (def != null) {
          _tiles = [..._tiles, def];
          await _saveTiles();
        }
      }
    } else {
      _enabledBuiltInApps.remove(packageName);
      _hiddenApps.remove(packageName);
    }
    await _prefs?.setStringList(
        keyEnabledBuiltInApps, _enabledBuiltInApps.toList());
    await _prefs?.setStringList(keyHiddenApps, _hiddenApps.toList());
    notifyListeners();
  }

  Future<void> setFullscreen(bool value) async {
    _fullscreen = value;
    await _prefs?.setBool(keyFullscreen, value);
    notifyListeners();
  }

  Future<void> setActionCenterEnabled(bool value) async {
    _actionCenterEnabled = value;
    await _prefs?.setBool(keyActionCenter, value);
    notifyListeners();
  }

  Future<void> setAnimationsEnabled(bool value) async {
    _animationsEnabled = value;
    await _prefs?.setBool(keyAnimationsEnabled, value);
    notifyListeners();
  }

  Future<void> setAnimationScheme(String value) async {
    _animationScheme = value == 'win10' ? 'win10' : 'wp81';
    await _prefs?.setString(keyAnimationScheme, _animationScheme);
    notifyListeners();
  }

  Future<void> setAnimationDurationMs(int value) async {
    _animationDurationMs = value.clamp(220, 800);
    await _prefs?.setInt(keyAnimationDurationMs, _animationDurationMs);
    notifyListeners();
  }

  Future<void> setIconPackOnTiles(bool value) async {
    _iconPackOnTiles = value;
    await _prefs?.setBool(keyIconPackTiles, value);
    notifyListeners();
  }

  Future<void> setAppListSearchFocus(bool value) async {
    _appListSearchFocus = value;
    await _prefs?.setBool(keyAppListSearchFocus, value);
    notifyListeners();
  }

  Future<void> setAppListGridView(bool value) async {
    _appListGridView = value;
    await _prefs?.setBool(keyAppListGridView, value);
    notifyListeners();
  }

  Future<void> setAppListShowLetterHeaders(bool value) async {
    _appListShowLetterHeaders = value;
    await _prefs?.setBool(keyAppListShowLetterHeaders, value);
    notifyListeners();
  }

  Future<void> setAppListGridColumns(int value) async {
    _appListGridColumns = value.clamp(3, 6);
    await _prefs?.setInt(keyAppListGridColumns, _appListGridColumns);
    notifyListeners();
  }

  Future<void> setAppListShowIcons(bool value) async {
    _appListShowIcons = value;
    await _prefs?.setBool(keyAppListShowIcons, value);
    notifyListeners();
  }

  Future<void> setAppListTransparentBg(bool value) async {
    _appListTransparentBg = value;
    await _prefs?.setBool(keyAppListTransparentBg, value);
    notifyListeners();
  }

  Future<void> setAppListBgTransparency(double value) async {
    _appListBgTransparency = value.clamp(0.0, 1.0);
    await _prefs?.setDouble(keyAppListBgTransparency, _appListBgTransparency);
    notifyListeners();
  }

  Future<void> setPlainAppIcons(bool value) async {
    _plainAppIcons = value;
    await _prefs?.setBool(keyPlainAppIcons, value);
    notifyListeners();
  }

  Future<void> setOnboardingCompleted(bool value) async {
    _onboardingCompleted = value;
    await _prefs?.setBool(keyOnboardingCompleted, value);
    notifyListeners();
  }

  Future<void> autoPinTopApps(
    List<String> topPackages,
    List<AppInfo> allApps,
  ) async {
    const defaultBuiltInToPin = {
      'system.zune',
      'system.files',
      'system.alarms',
      'system.settings',
    };
    _enabledBuiltInApps.addAll(defaultBuiltInToPin);
    _hiddenApps.removeAll(defaultBuiltInToPin);
    await _prefs?.setStringList(
        keyEnabledBuiltInApps, _enabledBuiltInApps.toList());
    await _prefs?.setStringList(keyHiddenApps, _hiddenApps.toList());

    final userApps = {
      for (final a in allApps)
        if (!a.isSystemApp && !a.packageName.startsWith('system.'))
          a.packageName: a,
    };

    final selected = <AppInfo>[];
    final seen = <String>{};

    for (final pkg in topPackages) {
      final app = userApps[pkg];
      if (app != null && seen.add(pkg)) {
        selected.add(app);
        if (selected.length >= 10) break;
      }
    }

    if (selected.length < 10) {
      for (final app in userApps.values) {
        if (seen.add(app.packageName)) {
          selected.add(app);
          if (selected.length >= 10) break;
        }
      }
    }

    final defaultsByPkg = {
      for (final t in defaultStartTiles()) t.packageName: t,
    };

    Tile? makeBuiltIn(String pkg, TileSize size, int index) {
      final def = defaultsByPkg[pkg];
      if (def == null) return null;
      return Tile(
        id: def.id,
        label: def.label,
        packageName: def.packageName,
        size: size,
        index: index,
        kind: def.kind,
        customColor: def.customColor,
        customIconAsset: def.customIconAsset,
      );
    }

    Tile makeUserApp(AppInfo app, TileSize size, int index) {
      return Tile(
        id: 'auto_${app.packageName}_$index',
        label: _customNames[app.packageName] ?? app.name,
        packageName: app.packageName,
        size: size,
        index: index,
        kind: TileKind.app,
      );
    }

    final newTiles = <Tile>[];
    void addTile(Tile? t) {
      if (t != null) newTiles.add(t);
    }

    // Row 0-1: Alarms (2x2) | Files (2x2)
    addTile(makeBuiltIn('system.alarms', TileSize.medium, newTiles.length));
    addTile(makeBuiltIn('system.files', TileSize.medium, newTiles.length));

    // Row 2-3: Top app #1 (2x2) | Music (2x2)
    if (selected.isNotEmpty) {
      addTile(makeUserApp(selected[0], TileSize.medium, newTiles.length));
    }
    addTile(makeBuiltIn('system.zune', TileSize.medium, newTiles.length));

    // Row 4: Launcher Configurations (2x1) | Top app #2 (2x1)
    addTile(makeBuiltIn('system.settings', TileSize.smallWide, newTiles.length));
    if (selected.length > 1) {
      addTile(makeUserApp(selected[1], TileSize.smallWide, newTiles.length));
    }

    // Row 5-6: Top app #3 (2x1) | Top app #4 (2x2) | Top app #5 (2x1 under #3)
    if (selected.length > 2) {
      addTile(makeUserApp(selected[2], TileSize.smallWide, newTiles.length));
    }
    if (selected.length > 3) {
      addTile(makeUserApp(selected[3], TileSize.medium, newTiles.length));
    }
    if (selected.length > 4) {
      addTile(makeUserApp(selected[4], TileSize.smallWide, newTiles.length));
    }

    // Row 7: 4x small (1x1) top apps
    for (int i = 5; i < 9 && i < selected.length; i++) {
      addTile(makeUserApp(selected[i], TileSize.small, newTiles.length));
    }

    _tiles = newTiles;
    await _saveTiles();
    notifyListeners();
  }

  Future<void> setPhotoTileVideos(bool value) async {
    _photoTileVideos = value;
    await _prefs?.setBool(keyPhotoTileVideos, value);
    notifyListeners();
  }

  Future<void> toggleNewsFeed(String id) async {
    if (_newsFeeds.contains(id)) {
      _newsFeeds.remove(id);
    } else {
      _newsFeeds.add(id);
    }
    await _prefs?.setStringList(keyNewsFeeds, _newsFeeds.toList());
    notifyListeners();
  }

  Future<void> toggleHiddenApp(String packageName) async {
    if (_hiddenApps.contains(packageName)) {
      _hiddenApps.remove(packageName);
    } else {
      _hiddenApps.add(packageName);
    }
    await _prefs?.setStringList(keyHiddenApps, _hiddenApps.toList());
    notifyListeners();
  }

  Future<void> setCustomName(String packageName, String? name) async {
    if (name == null || name.trim().isEmpty) {
      _customNames.remove(packageName);
    } else {
      _customNames[packageName] = name.trim();
    }
    await _prefs?.setString(keyCustomNamesJson, jsonEncode(_customNames));
    notifyListeners();
  }

  Future<void> updateTiles(List<Tile> newTiles) async {
    _tiles = List.from(newTiles);
    for (int i = 0; i < _tiles.length; i++) {
      _tiles[i].index = i;
    }
    await _saveTiles();
    notifyListeners();
  }

  Future<void> updateFolder(String folderId, List<Tile> items) async {
    if (items.isEmpty) {
      _folders.remove(folderId);
      _tiles.removeWhere((t) => t.id == folderId);
      await _saveTiles();
    } else {
      _folders[folderId] = items;
    }
    await _saveFolders();
    notifyListeners();
  }

  Future<void> pinApp(AppInfo app) async {
    if (_tiles.any((t) => t.packageName == app.packageName)) return;
    final tile = Tile(
      id: 'app_${app.packageName}_${DateTime.now().millisecondsSinceEpoch}',
      label: _customNames[app.packageName] ?? app.name,
      packageName: app.packageName,
      size: TileSize.medium,
      index: _tiles.length,
      kind: app.isSystemApp ? TileKind.systemApp : TileKind.app,
    );
    _tiles.add(tile);
    await _saveTiles();
    notifyListeners();
  }

  Future<void> unpinTile(String tileId) async {
    _tiles.removeWhere((t) => t.id == tileId);
    _folders.remove(tileId);
    await _saveTiles();
    await _saveFolders();
    notifyListeners();
  }

  Future<void> createFolderFromTiles(Tile dragged, Tile target) async {
    if (target.kind == TileKind.folder) {
      final list = List<Tile>.from(_folders[target.id] ?? []);
      list.add(dragged);
      _folders[target.id] = list;
      _tiles.removeWhere((t) => t.id == dragged.id);
    } else {
      final folderId = 'folder_${DateTime.now().millisecondsSinceEpoch}';
      final folderTile = Tile(
        id: folderId,
        label: 'Folder',
        packageName: folderId,
        size: TileSize.medium,
        index: target.index,
        kind: TileKind.folder,
      );
      final targetIdx = _tiles.indexWhere((t) => t.id == target.id);
      if (targetIdx >= 0) {
        _tiles[targetIdx] = folderTile;
      } else {
        _tiles.add(folderTile);
      }
      _tiles.removeWhere((t) => t.id == dragged.id);
      _folders[folderId] = [target, dragged];
    }
    await _saveTiles();
    await _saveFolders();
    notifyListeners();
  }

  Future<void> setKeyboardSettings({
    String? layout,
    bool? haptics,
    bool? sounds,
    bool? autocorrect,
    String? giphyKey,
    double? heightScale,
  }) async {
    if (layout != null) {
      _kbLayout = layout;
      await _prefs?.setString(keyKbLayout, layout);
    }
    if (haptics != null) {
      _kbHaptics = haptics;
      await _prefs?.setBool(keyKbHaptics, haptics);
    }
    if (sounds != null) {
      _kbSounds = sounds;
      await _prefs?.setBool(keyKbSounds, sounds);
    }
    if (autocorrect != null) {
      _kbAutocorrect = autocorrect;
      await _prefs?.setBool(keyKbAutocorrect, autocorrect);
    }
    if (giphyKey != null) {
      _kbGiphyKey = giphyKey;
      await _prefs?.setString(keyKbGiphyKey, giphyKey);
    }
    if (heightScale != null) {
      _kbHeightScale = heightScale;
      await _prefs?.setDouble(keyKbHeight, heightScale);
    }
    notifyListeners();
  }

  String exportBackupJson() {
    return jsonEncode({
      keyAccent: _accent.value,
      keyDark: _isDark,
      keyStartBackground: _startBackground,
      keyStartBackgroundBlur: _startBackgroundBlur,
      keyDimAllTiles: _dimAllTiles,
      keyDimAmount: _dimAmount,
      keyRoundedTiles: _roundedTiles,
      keyTileCornerRadius: _tileCornerRadius,
      keyTileCounts: _tileCounts,
      keyColumns: _columns,
      keyOpenLinksInIe: _openLinksInIe,
      keyAccentNavBar: _accentNavBar,
      keyHideNavBar: _hideNavBar,
      keyFullscreen: _fullscreen,
      keyActionCenter: _actionCenterEnabled,
      keyTilesJson: _tiles.map((e) => e.toJson()).toList(),
      keyFoldersJson: _folders
          .map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList())),
    });
  }

  Future<void> importBackupJson(String raw) async {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    if (map[keyAccent] is int) await setAccent(Color(map[keyAccent] as int));
    if (map[keyDark] is bool) await setDark(map[keyDark] as bool);
    if (map.containsKey(keyStartBackground)) {
      await setStartBackground(map[keyStartBackground] as String?);
    }
    if (map[keyStartBackgroundBlur] is num) {
      await setStartBackgroundBlur(
          (map[keyStartBackgroundBlur] as num).toDouble());
    }
    if (map[keyColumns] is int) await setColumns(map[keyColumns] as int);
    if (map[keyTilesJson] is List) {
      final list = (map[keyTilesJson] as List)
          .map((e) => Tile.fromJson(e as Map<String, dynamic>))
          .toList();
      await updateTiles(list);
    }
    notifyListeners();
  }

  Future<void> _saveTiles() async {
    await _prefs?.setString(
      keyTilesJson,
      jsonEncode(_tiles.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _saveFolders() async {
    await _prefs?.setString(
      keyFoldersJson,
      jsonEncode(_folders
          .map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()))),
    );
  }
}
