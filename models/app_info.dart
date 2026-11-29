import 'dart:typed_data';

/// Represents an installed application or a built-in Metro system program.
class AppInfo {
  final String name;
  final String packageName;
  final Uint8List? iconBytes;
  final Uint8List? monochromeBytes;
  final bool isSystemApp;

  const AppInfo({
    required this.name,
    required this.packageName,
    this.iconBytes,
    this.monochromeBytes,
    this.isSystemApp = false,
  });

  AppInfo copyWith({
    String? name,
    String? packageName,
    Uint8List? iconBytes,
    Uint8List? monochromeBytes,
    bool? isSystemApp,
  }) {
    return AppInfo(
      name: name ?? this.name,
      packageName: packageName ?? this.packageName,
      iconBytes: iconBytes ?? this.iconBytes,
      monochromeBytes: monochromeBytes ?? this.monochromeBytes,
      isSystemApp: isSystemApp ?? this.isSystemApp,
    );
  }
}

/// Footprint of a tile measured in small-tile (1x1) grid cells.
class TileSize {
  final int cols;
  final int rows;

  const TileSize(this.cols, this.rows);

  static const small = TileSize(1, 1);
  static const smallWide = TileSize(2, 1);
  static const smallWide3 = TileSize(3, 1);
  static const smallWide4 = TileSize(4, 1);
  static const medium = TileSize(2, 2);
  static const mediumTall3 = TileSize(2, 3);
  static const mediumTall4 = TileSize(2, 4);
  static const wide = TileSize(4, 2);

  static const int maxRows = 8;

  static const List<TileSize> cycle = [
    small,
    smallWide,
    smallWide3,
    smallWide4,
    medium,
    mediumTall3,
    mediumTall4,
    wide,
  ];

  static final Map<TileSize, String> _legacyNames = {
    small: 'SMALL',
    smallWide: 'SMALL_WIDE',
    smallWide3: 'SMALL_WIDE_3',
    smallWide4: 'SMALL_WIDE_4',
    medium: 'MEDIUM',
    mediumTall3: 'MEDIUM_TALL_3',
    mediumTall4: 'MEDIUM_TALL_4',
    wide: 'WIDE',
  };

  String get name => _legacyNames[this] ?? '${cols}x$rows';

  bool get canShowText => cols > 1 || rows > 1;
  bool get hasTwoTextLines => canShowText;
  bool get isStrip => rows == 1 && cols > 1;

  TileSize next() {
    final idx = cycle.indexOf(this);
    if (idx < 0) return small;
    return cycle[(idx + 1) % cycle.length];
  }

  static TileSize fromName(String? name) {
    if (name == null || name.isEmpty) return medium;
    for (final entry in _legacyNames.entries) {
      if (entry.value == name) return entry.key;
    }
    final parts = name.split('x');
    if (parts.length != 2) return medium;
    final c = int.tryParse(parts[0]);
    final r = int.tryParse(parts[1]);
    if (c == null || r == null) return medium;
    return forSpan(c, r);
  }

  static TileSize forSpan(int cols, int rows) =>
      TileSize(cols < 1 ? 1 : cols, rows.clamp(1, maxRows));

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TileSize && cols == other.cols && rows == other.rows;

  @override
  int get hashCode => Object.hash(cols, rows);
}

enum TileKind {
  app,
  systemApp,
  folder,
  urlShortcut,
  liveCalendar,
  liveClock,
  liveWeather,
  liveNews,
  livePhotos,
  livePeople,
  liveBattery,
}

/// A tile pinned to the Start screen or inside a Live Folder.
class Tile {
  final String id;
  String label;
  final String packageName;
  TileSize size;
  int index;
  final TileKind kind;
  int? customColor;
  String? customIconAsset;

  Tile({
    required this.id,
    required this.label,
    required this.packageName,
    required this.size,
    required this.index,
    required this.kind,
    this.customColor,
    this.customIconAsset,
  });

  bool get isBuiltIn =>
      kind == TileKind.liveCalendar ||
      kind == TileKind.liveClock ||
      kind == TileKind.liveWeather ||
      kind == TileKind.liveNews ||
      kind == TileKind.livePhotos ||
      kind == TileKind.livePeople ||
      kind == TileKind.liveBattery;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'packageName': packageName,
        'size': size.name,
        'index': index,
        'kind': kind.name,
        'customColor': customColor,
        'customIconAsset': customIconAsset,
      };

  factory Tile.fromJson(Map<String, dynamic> json) => Tile(
        id: json['id'] as String,
        label: json['label'] as String? ?? '',
        packageName: json['packageName'] as String? ?? '',
        size: TileSize.fromName(json['size'] as String?),
        index: json['index'] as int? ?? 0,
        kind: TileKind.values.firstWhere(
          (k) => k.name == json['kind'],
          orElse: () => TileKind.app,
        ),
        customColor: json['customColor'] as int?,
        customIconAsset: json['customIconAsset'] as String?,
      );
}

/// A notification entry displayed in Action Center & on Live Tiles.
class ShadeEntry {
  final String key;
  final String packageName;
  final String appName;
  final String title;
  final String text;
  final int timestampMs;
  final bool isOngoing;
  final int count;

  const ShadeEntry({
    required this.key,
    required this.packageName,
    required this.appName,
    required this.title,
    required this.text,
    required this.timestampMs,
    this.isOngoing = false,
    this.count = 1,
  });
}

/// System radio & battery status shown in WP81StatusBar.
class SystemStatus {
  final int signalBars; // 0..4
  final String networkType; // 'LTE', '4G', 'H+', '3G', 'E', ''
  final String carrierName;
  final int batteryLevel; // 0..100
  final bool isCharging;
  final bool bluetoothConnected;
  final bool airplaneMode;
  final bool wifiEnabled;

  const SystemStatus({
    this.signalBars = 4,
    this.networkType = 'LTE',
    this.carrierName = 'Windows Phone',
    this.batteryLevel = 86,
    this.isCharging = false,
    this.bluetoothConnected = false,
    this.airplaneMode = false,
    this.wifiEnabled = true,
  });
}
