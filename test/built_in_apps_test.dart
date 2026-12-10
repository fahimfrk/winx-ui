import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:metro_win10_launcher/services/platform_bridge.dart';
import 'package:metro_win10_launcher/wp81/wp81_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('only retained apps and launcher configurations are registered', () {
    expect(
        PlatformBridge.builtInApps().map((app) => app.packageName),
        unorderedEquals([
          'system.files',
          'system.welcome',
          'system.zune',
          'system.settings'
        ]));
  });

  test('loading old tiles and restoring a backup removes retired apps',
      () async {
    Map<String, String> tile(String id, String kind) =>
        {'id': id, 'packageName': id, 'kind': kind};
    final retired = tile('system.weather', 'liveWeather');
    final files = tile('system.files', 'livePhotos');
    final folder = tile('folder_1', 'folder');
    final installed = tile('com.example.app', 'app');
    SharedPreferences.setMockInitialValues({
      WP81Settings.keyTilesJson: jsonEncode([retired, files, folder]),
      WP81Settings.keyFoldersJson: jsonEncode({
        'folder_1': [retired, installed]
      }),
    });
    final settings = WP81Settings();
    await settings.init();
    expect(settings.tiles.map((tile) => tile.id), ['system.files', 'folder_1']);
    expect(settings.folders['folder_1']!.single.id, 'com.example.app');

    await settings.importBackupJson(jsonEncode({
      WP81Settings.keyTilesJson: [installed, retired],
    }));
    expect(settings.tiles.single.id, 'com.example.app');
  });
}
