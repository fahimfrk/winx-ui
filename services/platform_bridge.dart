import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/app_info.dart';

/// Platform channel bridge for Android-specific launcher & system features.
/// Falls back cleanly to sensible defaults when running on desktop/web or
/// when optional Android permissions are not yet granted.
class PlatformBridge {
  static const MethodChannel _channel =
      MethodChannel('com.windowsphone.fahimfrk/platform');
  static VoidCallback? _onAppsChanged;
  static VoidCallback? _onHomePressed;
  static ValueChanged<String>? _onMediaAction;

  static void _syncMethodCallHandler() {
    if (_onAppsChanged == null &&
        _onHomePressed == null &&
        _onMediaAction == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onAppsChanged') {
        _onAppsChanged?.call();
      } else if (call.method == 'onHomePressed') {
        _onHomePressed?.call();
      } else if (call.method == 'onMediaAction') {
        final action = call.arguments?.toString();
        if (action != null) _onMediaAction?.call(action);
      }
    });
  }

  static void setOnAppsChangedListener(VoidCallback? listener) {
    _onAppsChanged = listener;
    _syncMethodCallHandler();
  }

  static void setOnHomePressedListener(VoidCallback? listener) {
    _onHomePressed = listener;
    _syncMethodCallHandler();
  }

  static void setOnMediaActionListener(ValueChanged<String>? listener) {
    _onMediaAction = listener;
    _syncMethodCallHandler();
  }

  static Future<void> updateMediaNotification({
    required String title,
    required String artist,
    required bool isPlaying,
  }) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('updateMediaNotification', {
        'title': title,
        'artist': artist,
        'isPlaying': isPlaying,
      });
    } catch (_) {}
  }

  static Future<void> clearMediaNotification() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('clearMediaNotification');
    } catch (_) {}
  }

  static Future<bool> hasStoragePermission() async {
    if (!isAndroid) return true;
    try {
      final res = await _channel.invokeMethod<bool>('hasStoragePermission');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestStoragePermission() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('requestStoragePermission');
    } catch (_) {}
  }

  static Future<
      List<({String name, String path, String kind, int totalBytes, int usedBytes})>>
      getStorageVolumes() async {
    if (!isAndroid) return const [];
    try {
      final raw = await _channel.invokeMethod<List>('getStorageVolumes');
      if (raw == null) return const [];
      return [
        for (final item in raw)
          if (item is Map)
            (
              name: item['name']?.toString() ?? 'Storage',
              path: item['path']?.toString() ?? '',
              kind: item['kind']?.toString() ?? 'internal',
              totalBytes: (item['totalBytes'] as num?)?.toInt() ?? 0,
              usedBytes: (item['usedBytes'] as num?)?.toInt() ?? 0,
            ),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<Uint8List?> getApkIcon(String path) async {
    if (!isAndroid || path.isEmpty) return null;
    try {
      return await _channel.invokeMethod<Uint8List>('getApkIcon', {'path': path});
    } catch (_) {
      return null;
    }
  }

  static Future<void> setKeepScreenOn(bool enable) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('setKeepScreenOn', {'enable': enable});
    } catch (_) {}
  }

  static Future<bool> openFile(String path) async {
    if (!isAndroid || path.isEmpty) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('openFile', {'path': path});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static bool get isAndroid =>
      defaultTargetPlatform == TargetPlatform.android && !kIsWeb;

  /// Built-in Metro apps that always appear in the App List.
  static List<AppInfo> builtInApps() => const [
        AppInfo(
            name: 'Alarms', packageName: 'system.alarms', isSystemApp: true),
        AppInfo(
            name: 'Battery Saver',
            packageName: 'system.battery',
            isSystemApp: true),
        AppInfo(
            name: 'Calculator',
            packageName: 'system.calculator',
            isSystemApp: true),
        AppInfo(
            name: 'Calendar',
            packageName: 'system.calendar',
            isSystemApp: true),
        AppInfo(
            name: 'Cortana', packageName: 'system.cortana', isSystemApp: true),
        AppInfo(name: 'Files', packageName: 'system.files', isSystemApp: true),
        AppInfo(
            name: 'Internet Explorer',
            packageName: 'system.ie',
            isSystemApp: true),
        AppInfo(
            name: 'Messaging',
            packageName: 'system.messaging',
            isSystemApp: true),
        AppInfo(
            name: 'Minesweeper',
            packageName: 'system.minesweeper',
            isSystemApp: true),
        AppInfo(name: 'Music', packageName: 'system.zune', isSystemApp: true),
        AppInfo(name: 'News', packageName: 'system.news', isSystemApp: true),
        AppInfo(
            name: 'Notepad', packageName: 'system.notepad', isSystemApp: true),
        AppInfo(
            name: 'People', packageName: 'system.people', isSystemApp: true),
        AppInfo(name: 'Phone', packageName: 'system.phone', isSystemApp: true),
        AppInfo(
            name: 'Launcher Configurations',
            packageName: 'system.settings',
            isSystemApp: true),
        AppInfo(
            name: 'Solitaire',
            packageName: 'system.solitaire',
            isSystemApp: true),
        AppInfo(
            name: 'Weather', packageName: 'system.weather', isSystemApp: true),
        AppInfo(
            name: 'Welcome', packageName: 'system.welcome', isSystemApp: true),
      ];

  static Future<List<AppInfo>> getInstalledApps() async {
    final result = <AppInfo>[...builtInApps()];
    if (!isAndroid) return result;
    try {
      final list = await _channel
          .invokeListMethod<Map<dynamic, dynamic>>('getInstalledApps');
      if (list != null) {
        for (final item in list) {
          result.add(AppInfo(
            name: item['name']?.toString() ?? '',
            packageName: item['packageName']?.toString() ?? '',
            iconBytes: item['icon'] as Uint8List?,
            monochromeBytes: item['monochrome'] as Uint8List?,
            isSystemApp: false,
          ));
        }
      }
    } catch (_) {}
    return result;
  }

  static Future<bool> launchApp(
    String packageName, {
    String animationScheme = 'win10',
  }) async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('launchApp', {
            'packageName': packageName,
            'animationScheme': animationScheme,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openAppInfo(String packageName) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('openAppInfo', {'packageName': packageName});
    } catch (_) {}
  }

  static Future<void> uninstallApp(String packageName) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('uninstallApp', {'packageName': packageName});
    } catch (_) {}
  }

  static Future<SystemStatus> getSystemStatus() async {
    if (!isAndroid) return const SystemStatus();
    try {
      final map =
          await _channel.invokeMapMethod<String, dynamic>('getSystemStatus');
      if (map == null) return const SystemStatus();
      return SystemStatus(
        signalBars: (map['signalBars'] as int?) ?? 4,
        networkType: (map['networkType'] as String?) ?? 'LTE',
        carrierName: (map['carrierName'] as String?) ?? 'Windows Phone',
        batteryLevel: (map['batteryLevel'] as int?) ?? 86,
        isCharging: (map['isCharging'] as bool?) ?? false,
        bluetoothConnected: (map['bluetoothConnected'] as bool?) ?? false,
        airplaneMode: (map['airplaneMode'] as bool?) ?? false,
        wifiEnabled: (map['wifiEnabled'] as bool?) ?? true,
      );
    } catch (_) {
      return const SystemStatus();
    }
  }

  static Future<List<ShadeEntry>> getNotifications() async {
    if (!isAndroid) return [];
    try {
      final list = await _channel
          .invokeListMethod<Map<dynamic, dynamic>>('getNotifications');
      if (list == null) return [];
      return list
          .map((m) => ShadeEntry(
                key: m['key']?.toString() ?? '',
                packageName: m['packageName']?.toString() ?? '',
                appName: m['appName']?.toString() ?? '',
                title: m['title']?.toString() ?? '',
                text: m['text']?.toString() ?? '',
                timestampMs: (m['timestamp'] as int?) ?? 0,
                isOngoing: (m['isOngoing'] as bool?) ?? false,
                count: (m['count'] as int?) ?? 1,
              ))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> dismissNotification(String key) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('dismissNotification', {'key': key});
    } catch (_) {}
  }

  static Future<void> clearAllNotifications() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('clearAllNotifications');
    } catch (_) {}
  }

  static Future<void> expandSystemShade() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('expandSystemShade');
    } catch (_) {}
  }

  static Future<void> openQuickSetting(String setting) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('openQuickSetting', {'setting': setting});
    } catch (_) {}
  }

  static Future<void> openAndroidSettings() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('openAndroidSettings');
    } catch (_) {}
  }

  static Future<bool> isNotificationAccessGranted() async {
    if (!isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>('isNotificationAccessGranted') ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isDefaultLauncher() async {
    if (!isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>('isDefaultLauncher') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestDefaultLauncher() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('requestDefaultLauncher');
    } catch (_) {}
  }

  static Future<bool> isUsageAccessGranted() async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('isUsageAccessGranted') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openUsageAccessSettings() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('openUsageAccessSettings');
    } catch (_) {}
  }

  static Future<List<String>> getTopUsedApps({int limit = 10}) async {
    if (!isAndroid) return [];
    try {
      final list = await _channel
          .invokeListMethod<String>('getTopUsedApps', {'limit': limit});
      return list ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<void> openNotificationAccessSettings() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('openNotificationAccessSettings');
    } catch (_) {}
  }

  static Future<void> openKeyboardSettings() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('openKeyboardSettings');
    } catch (_) {}
  }

  static Future<void> requestDefaultBrowser() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('requestDefaultBrowser');
    } catch (_) {}
  }

  static Future<void> setFullscreen(bool enabled) async {
    if (!isAndroid) return;
    try {
      await SystemChrome.setEnabledSystemUIMode(
        enabled ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      );
    } catch (_) {}
  }

  static Future<void> placeCall(String number) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('placeCall', {'number': number});
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> getContacts() async {
    if (!isAndroid) return [];
    try {
      final list =
          await _channel.invokeListMethod<Map<dynamic, dynamic>>('getContacts');
      return list?.map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getCallLogs() async {
    if (!isAndroid) return [];
    try {
      final list =
          await _channel.invokeListMethod<Map<dynamic, dynamic>>('getCallLogs');
      return list?.map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getSmsThreads() async {
    if (!isAndroid) return [];
    try {
      final list = await _channel
          .invokeListMethod<Map<dynamic, dynamic>>('getSmsThreads');
      return list?.map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getMediaAudio() async {
    if (!isAndroid) return [];
    try {
      final list = await _channel
          .invokeListMethod<Map<dynamic, dynamic>>('getMediaAudio');
      return list?.map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<Uint8List?> getAudioThumbnail({
    required String uri,
    String? albumId,
  }) async {
    if (!isAndroid) return null;
    try {
      return await _channel.invokeMethod<Uint8List>('getAudioThumbnail', {
        'uri': uri,
        'albumId': albumId,
      });
    } catch (_) {
      return null;
    }
  }

  static Future<List<String>> getGalleryPhotos() async {
    if (!isAndroid) return [];
    try {
      final list = await _channel.invokeListMethod<String>('getGalleryPhotos');
      return list ?? [];
    } catch (_) {
      return [];
    }
  }
}
