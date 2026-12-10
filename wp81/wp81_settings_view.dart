import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/platform_bridge.dart';
import 'widgets/metro_controls.dart';
import 'wp81_palette.dart';
import 'wp81_settings.dart';

/// Two-level Windows Phone 8.1 Settings page.
class WP81SettingsView extends StatefulWidget {
  final WP81Settings settings;
  final WP81Palette palette;
  final VoidCallback onOpenWelcome;
  final VoidCallback onOpenKeyboardSettings;
  final ValueChanged<String> onToast;

  const WP81SettingsView({
    super.key,
    required this.settings,
    required this.palette,
    required this.onOpenWelcome,
    required this.onOpenKeyboardSettings,
    required this.onToast,
  });

  @override
  State<WP81SettingsView> createState() => WP81SettingsViewState();
}

class WP81SettingsViewState extends State<WP81SettingsView> {
  static const List<String> _categories = [
    'theme',
    'start+wall',
    'app list',
    'launcher apps',
    'system',
    'backup+restore',
    'about',
  ];

  bool handleBack() => false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final s = widget.settings;

    return MetroPanorama(
      title: 'settings',
      sections: _categories,
      palette: p,
      children: [
        for (final category in _categories)
          _buildCategoryPage(category, s, p),
      ],
    );
  }

  Widget _buildCategoryPage(String category, WP81Settings s, WP81Palette p) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
      children: [
        if (category == 'theme') ..._themeItems(s, p),
        if (category == 'start+wall') ..._startWallItems(s, p),
        if (category == 'app list') ..._appListItems(s, p),
        if (category == 'launcher apps') ..._launcherAppsItems(s, p),
        if (category == 'system') ..._systemItems(s, p),
        if (category == 'backup+restore') ..._backupItems(s, p),
        if (category == 'about') ..._aboutItems(p),
      ],
    );
  }

  List<Widget> _aboutItems(WP81Palette p) {
    return [
      Text(
        'winxui',
        style: TextStyle(
          fontFamily: 'SegoeUI',
          fontSize: 24,
          fontWeight: FontWeight.w300,
          color: p.foreground,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        'Windows Phone 8.1 / Windows 10 Mobile Metro launcher.',
        style: TextStyle(
          fontFamily: 'SegoeUI',
          fontSize: 14,
          color: p.foregroundSubtle,
        ),
      ),
      const SizedBox(height: 18),
      _ActionRow(
        title: 'welcome & release notes',
        subtitle: 'view app introduction, features and version info',
        palette: p,
        onTap: widget.onOpenWelcome,
      ),
    ];
  }

  List<Widget> _themeItems(WP81Settings s, WP81Palette p) {
    return [
      Text(
        'Background',
        style: TextStyle(fontFamily: 'SegoeUI', fontSize: 19, color: p.foreground),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: _ChoiceBox(
              label: 'dark',
              selected: s.isDark,
              palette: p,
              onTap: () => s.setDark(true),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _ChoiceBox(
              label: 'light',
              selected: !s.isDark,
              palette: p,
              onTap: () => s.setDark(false),
            ),
          ),
        ],
      ),
      const SizedBox(height: 22),
      Text(
        'Accent colour',
        style: TextStyle(fontFamily: 'SegoeUI', fontSize: 19, color: p.foreground),
      ),
      const SizedBox(height: 10),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
        ),
        itemCount: WP81Palette.accents.length,
        itemBuilder: (context, idx) {
          final item = WP81Palette.accents[idx];
          final sel = s.accent.value == item.color.value;
          return GestureDetector(
            onTap: () => s.setAccent(item.color),
            child: Container(
              decoration: BoxDecoration(
                color: item.color,
                border: sel ? Border.all(color: p.foreground, width: 3) : null,
              ),
              alignment: Alignment.bottomLeft,
              padding: const EdgeInsets.all(4),
              child: Text(
                item.name.toLowerCase(),
                style: const TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 10,
                  color: Colors.white,
                ),
              ),
            ),
          );
        },
      ),
    ];
  }

  List<Widget> _startWallItems(WP81Settings s, WP81Palette p) {
    return [
      Text(
        'Start background',
        style: TextStyle(fontFamily: 'SegoeUI', fontSize: 19, color: p.foreground),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 88,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: 34,
          itemBuilder: (context, idx) {
            if (idx == 0) {
              final sel = s.startBackground == null;
              return GestureDetector(
                onTap: () => s.setStartBackground(null),
                child: Container(
                  width: 64,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: p.chrome,
                    border: sel ? Border.all(color: p.accent, width: 3) : null,
                  ),
                  alignment: Alignment.center,
                  child: Text('none', style: TextStyle(color: p.onChrome, fontSize: 12)),
                ),
              );
            }
            if (idx == 1) {
              return GestureDetector(
                onTap: () async {
                  final picker = ImagePicker();
                  final file = await picker.pickImage(source: ImageSource.gallery);
                  if (file != null) await s.setStartBackground(file.path);
                },
                child: Container(
                  width: 64,
                  margin: const EdgeInsets.only(right: 8),
                  color: p.accent,
                  alignment: Alignment.center,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.photo_library, color: Colors.white, size: 22),
                      SizedBox(height: 4),
                      Text('browse', style: TextStyle(color: Colors.white, fontSize: 11)),
                    ],
                  ),
                ),
              );
            }
            final num = idx - 1;
            final asset = 'assets/wallpapers/Lumia Wallpaper $num.jpg';
            final sel = s.startBackground == asset;
            return GestureDetector(
              onTap: () => s.setStartBackground(asset),
              child: Container(
                width: 64,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  border: sel ? Border.all(color: p.accent, width: 3) : null,
                ),
                child: Image.asset(asset, fit: BoxFit.cover),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 14),
      MetroSlider(
        title: 'Background blur',
        valueLabel: '${(s.startBackgroundBlur * 100).round()}%',
        value: s.startBackgroundBlur,
        onChanged: s.setStartBackgroundBlur,
        palette: p,
      ),
      MetroToggle(
        title: 'Show more tiles (columns)',
        subtitle: 'Currently ${s.columns} columns wide',
        value: s.columns >= 6,
        onChanged: (v) => s.setColumns(v ? 6 : 4),
        palette: p,
      ),
      MetroSlider(
        title: 'Grid columns',
        valueLabel: '${s.columns}',
        value: s.columns.toDouble(),
        min: 3,
        max: 12,
        onChanged: (v) => s.setColumns(v.round()),
        palette: p,
      ),
      MetroToggle(
        title: 'Tile colours from app icons',
        subtitle: 'Tint each tile using its app icon colour',
        value: s.iconColorTiles,
        onChanged: s.setIconColorTiles,
        palette: p,
      ),
      MetroToggle(
        title: 'Transparent tiles',
        subtitle: 'Remove background colour from all tiles',
        value: s.transparentTiles,
        onChanged: s.setTransparentTiles,
        palette: p,
      ),
      if (s.transparentTiles) ...[
        MetroToggle(
          title: 'Tile separation border',
          subtitle: 'Show a border around transparent tiles',
          value: s.transparentTileBorder,
          onChanged: s.setTransparentTileBorder,
          palette: p,
        ),
        if (s.transparentTileBorder)
          MetroSlider(
            title: 'Border blur',
            valueLabel: '${(s.transparentTileBorderBlur * 100).round()}%',
            value: s.transparentTileBorderBlur,
            onChanged: s.setTransparentTileBorderBlur,
            palette: p,
          ),
      ],
      MetroToggle(
        title: 'Dim all tiles',
        value: s.dimAllTiles,
        onChanged: s.setDimAllTiles,
        palette: p,
      ),
      if (s.dimAllTiles)
        MetroSlider(
          title: 'Dim amount',
          valueLabel: '${(s.dimAmount * 100).round()}%',
          value: s.dimAmount,
          max: 0.85,
          onChanged: s.setDimAmount,
          palette: p,
        ),
      MetroToggle(
        title: 'Rounded tile corners',
        subtitle: 'Round the corners of Start screen tiles',
        value: s.roundedTiles,
        onChanged: s.setRoundedTiles,
        palette: p,
      ),
      if (s.roundedTiles)
        MetroSlider(
          title: 'Corner radius',
          valueLabel: '${s.tileCornerRadius.round()} px',
          value: s.tileCornerRadius,
          min: 4,
          max: 28,
          onChanged: s.setTileCornerRadius,
          palette: p,
        ),
      MetroToggle(
        title: 'Notification counts on tiles',
        subtitle: 'Off shows an accent-opposite dot instead',
        value: s.tileCounts,
        onChanged: s.setTileCounts,
        palette: p,
      ),
      MetroToggle(
        title: 'Icon without metro tile',
        subtitle: 'Show app icons directly without colored tile background',
        value: s.plainAppIcons,
        onChanged: s.setPlainAppIcons,
        palette: p,
      ),
      MetroToggle(
        title: 'Icon pack on Start tiles',
        value: s.iconPackOnTiles,
        onChanged: s.setIconPackOnTiles,
        palette: p,
      ),
      MetroToggle(
        title: 'Include videos on Photos tile',
        value: s.photoTileVideos,
        onChanged: s.setPhotoTileVideos,
        palette: p,
      ),
    ];
  }

  List<Widget> _appListItems(WP81Settings s, WP81Palette p) {
    return [
      MetroToggle(
        title: 'Grid view',
        subtitle: 'Show apps in a compact icon grid instead of a list',
        value: s.appListGridView,
        onChanged: s.setAppListGridView,
        palette: p,
      ),
      if (s.appListGridView)
        MetroSlider(
          title: 'Grid columns',
          valueLabel: '${s.appListGridColumns}',
          value: s.appListGridColumns.toDouble(),
          min: 3,
          max: 6,
          onChanged: (v) => s.setAppListGridColumns(v.round()),
          palette: p,
        ),
      MetroToggle(
        title: 'Show alphabetical headers',
        subtitle: 'Display A–Z letter squares and jump grid headers',
        value: s.appListShowLetterHeaders,
        onChanged: s.setAppListShowLetterHeaders,
        palette: p,
      ),
      MetroToggle(
        title: 'Show app icons',
        value: s.appListShowIcons,
        onChanged: s.setAppListShowIcons,
        palette: p,
      ),
      MetroToggle(
        title: 'Focus search on app list open',
        value: s.appListSearchFocus,
        onChanged: s.setAppListSearchFocus,
        palette: p,
      ),
      MetroToggle(
        title: 'Transparent wallpaper background',
        subtitle: 'Show Start screen wallpaper behind the App List',
        value: s.appListTransparentBg,
        onChanged: s.setAppListTransparentBg,
        palette: p,
      ),
      if (s.appListTransparentBg)
        MetroSlider(
          title: 'Background transparency',
          valueLabel: '${(s.appListBgTransparency * 100).round()}%',
          value: s.appListBgTransparency,
          min: 0.0,
          max: 1.0,
          onChanged: s.setAppListBgTransparency,
          palette: p,
        ),
    ];
  }

  List<Widget> _systemItems(WP81Settings s, WP81Palette p) {
    return [
      MetroToggle(
        title: 'Accent navigation bar',
        value: s.accentNavBar,
        onChanged: s.setAccentNavBar,
        palette: p,
      ),
      MetroToggle(
        title: 'Hide navigation keys',
        value: s.hideNavBar,
        onChanged: s.setHideNavBar,
        palette: p,
      ),
      MetroToggle(
        title: 'Hide launcher status bar',
        subtitle: 'Remove the top status bar from the launcher',
        value: s.hideStatusBar,
        onChanged: s.setHideStatusBar,
        palette: p,
      ),
      MetroToggle(
        title: 'Hide quick action bar',
        subtitle: 'Remove quick actions from Action Center',
        value: s.hideQuickActionBar,
        onChanged: s.setHideQuickActionBar,
        palette: p,
      ),
      MetroToggle(
        title: 'Fullscreen mode',
        value: s.fullscreen,
        onChanged: (v) {
          s.setFullscreen(v);
          PlatformBridge.setFullscreen(v);
        },
        palette: p,
      ),
      MetroToggle(
        title: 'WP8.1 Action Center',
        subtitle: 'Pull down at top for Action Center instead of Android shade',
        value: s.actionCenterEnabled,
        onChanged: s.setActionCenterEnabled,
        palette: p,
      ),
      MetroToggle(
        title: 'Open links in Internet Explorer',
        value: s.openLinksInIe,
        onChanged: s.setOpenLinksInIe,
        palette: p,
      ),
      MetroToggle(
        title: 'Shell animations',
        subtitle: 'Animate app launching, closing, and page navigation',
        value: s.animationsEnabled,
        onChanged: s.setAnimationsEnabled,
        palette: p,
      ),
      if (s.animationsEnabled) ...[
        const SizedBox(height: 6),
        Text(
          'Animation style',
          style: TextStyle(fontFamily: 'SegoeUI', fontSize: 17, color: p.foreground),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _ChoiceBox(
                label: 'wp 8.1',
                selected: s.animationScheme == 'wp81',
                palette: p,
                onTap: () => s.setAnimationScheme('wp81'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ChoiceBox(
                label: 'win 10 mobile',
                selected: s.animationScheme == 'win10',
                palette: p,
                onTap: () => s.setAnimationScheme('win10'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          s.animationScheme == 'wp81'
              ? '3D turnstile card rotations hinged on the left edge'
              : '2D Z-axis depth scaling, fades, and vertical slides',
          style: TextStyle(
            fontFamily: 'SegoeUI',
            fontSize: 12,
            color: p.foregroundSubtle,
          ),
        ),
        const SizedBox(height: 8),
        MetroSlider(
          title: 'Transition timing',
          valueLabel: '${s.animationDurationMs} ms',
          value: s.animationDurationMs.toDouble(),
          min: 220,
          max: 800,
          onChanged: (v) => s.setAnimationDurationMs(v.round()),
          palette: p,
        ),
      ],
      const SizedBox(height: 10),
      _ActionRow(
        title: 'WP8.1 Keyboard settings',
        subtitle: 'Layouts, haptics, sounds, GIPHY key',
        palette: p,
        onTap: widget.onOpenKeyboardSettings,
      ),
      _ActionRow(
        title: 'Notification access',
        subtitle: 'Grant permission for live tile badges & Action Center',
        palette: p,
        onTap: PlatformBridge.openNotificationAccessSettings,
      ),
      _ActionRow(
        title: 'Default browser',
        subtitle: 'Set Internet Explorer as default browser',
        palette: p,
        onTap: PlatformBridge.requestDefaultBrowser,
      ),
      _ActionRow(
        title: 'Phone settings',
        subtitle: 'Open Android system settings',
        palette: p,
        onTap: PlatformBridge.openAndroidSettings,
      ),
    ];
  }

  List<Widget> _launcherAppsItems(WP81Settings s, WP81Palette p) {
    final builtIn = PlatformBridge.builtInApps();
    return [
      Text(
        'Turn on built-in launcher apps to show them on the Start screen. They are hidden from the App List automatically.',
        style: TextStyle(
          fontFamily: 'SegoeUI',
          fontSize: 13,
          color: p.foregroundSubtle,
        ),
      ),
      const SizedBox(height: 12),
      for (final app in builtIn)
        if (app.packageName != 'system.settings')
          MetroToggle(
            title: app.name,
            value: s.isBuiltInAppEnabled(app.packageName),
            onChanged: (v) => s.setBuiltInAppEnabled(app.packageName, v),
            palette: p,
          ),
    ];
  }

  List<Widget> _backupItems(WP81Settings s, WP81Palette p) {
    return [
      _ActionRow(
        title: 'Reset Start screen',
        subtitle: 'Restore default WP8.1 Start tile layout',
        palette: p,
        onTap: () async {
          await s.updateTiles(WP81Settings.defaultStartTiles());
          widget.onToast('Start screen reset to defaults');
        },
      ),
    ];
  }
}

class _ChoiceBox extends StatelessWidget {
  final String label;
  final bool selected;
  final WP81Palette palette;
  final VoidCallback onTap;

  const _ChoiceBox({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 44,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? palette.accent : palette.chrome,
          border: Border.all(
            color: selected ? palette.foreground : Colors.transparent,
            width: 2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'SegoeUI',
            fontSize: 18,
            color: selected ? Colors.white : palette.onChrome,
          ),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final WP81Palette palette;
  final VoidCallback onTap;

  const _ActionRow({
    required this.title,
    required this.subtitle,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 20,
                fontWeight: FontWeight.w300,
                color: palette.foreground,
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 13,
                color: palette.foregroundSubtle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
