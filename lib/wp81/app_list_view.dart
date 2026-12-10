import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/app_info.dart';
import 'live_tile_faces.dart';
import 'widgets/metro_scroll_behavior.dart';
import 'widgets/tilt_effect.dart';
import 'wp81_palette.dart';
import 'wp81_settings.dart';

/// The Windows Phone 8.1 alphabetical App List with letter squares, Jump Grid,
/// search band (with web search fallback), and hidden-apps toggle.
class AppListView extends StatefulWidget {
  final WP81Settings settings;
  final WP81Palette palette;
  final List<AppInfo> apps;
  final ValueChanged<AppInfo> onLaunchApp;
  final ValueChanged<AppInfo> onLongPressApp;
  final ValueChanged<String> onSearchWeb;
  final VoidCallback onBackToStart;

  const AppListView({
    super.key,
    required this.settings,
    required this.palette,
    required this.apps,
    required this.onLaunchApp,
    required this.onLongPressApp,
    required this.onSearchWeb,
    required this.onBackToStart,
  });

  @override
  State<AppListView> createState() => AppListViewState();
}

class AppListViewState extends State<AppListView> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  bool _searchMode = false;
  bool _showingHidden = false;
  bool _jumpGridOpen = false;
  String _query = '';
  final Map<String, double> _sectionOffsets = {};

  void focusSearch() {
    setState(() => _searchMode = true);
    Future.delayed(const Duration(milliseconds: 50), () {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void closeOverlays() {
    if (_jumpGridOpen) {
      setState(() => _jumpGridOpen = false);
      return;
    }
    if (_searchMode) {
      setState(() {
        _searchMode = false;
        _query = '';
        _searchController.clear();
      });
    }
  }

  bool get hasOverlay => _jumpGridOpen || _searchMode;

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  static String _letterFor(String name) {
    if (name.isEmpty) return '#';
    final code = name.codeUnitAt(0);
    if (code >= 97 && code <= 122) return String.fromCharCode(code);
    if (code >= 65 && code <= 90) return String.fromCharCode(code + 32);
    return '#';
  }

  static final Map<String, ({Uint8List bytes, ImageProvider provider})>
      _iconProviderCache = {};

  static ImageProvider? _providerForApp(AppInfo app) {
    final bytes = app.iconBytes;
    if (bytes == null) return null;
    final cached = _iconProviderCache[app.packageName];
    if (cached != null && identical(cached.bytes, bytes)) {
      return cached.provider;
    }
    final provider = ResizeImage(
      MemoryImage(bytes),
      width: 96,
      height: 96,
    );
    _iconProviderCache[app.packageName] = (bytes: bytes, provider: provider);
    return provider;
  }

  @override
  Widget build(BuildContext context) {
    final hidden = widget.settings.hiddenApps;
    final customNames = widget.settings.customNames;

    final visibleApps = widget.apps
        .where((a) =>
            !a.isSystemApp ||
            widget.settings.isBuiltInAppEnabled(a.packageName))
        .where((a) => _showingHidden || !hidden.contains(a.packageName))
        .map((a) {
      final custom = customNames[a.packageName];
      return custom != null ? a.copyWith(name: custom) : a;
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    final filtered = _query.isEmpty
        ? visibleApps
        : visibleApps
            .where((a) => a.name.toLowerCase().contains(_query.toLowerCase()))
            .toList();

    // Group by letter
    final Map<String, List<AppInfo>> grouped = {};
    for (final app in filtered) {
      final key = _letterFor(app.name);
      grouped.putIfAbsent(key, () => []).add(app);
    }
    final keys = grouped.keys.toList()
      ..sort((a, b) {
        if (a == '#') return -1;
        if (b == '#') return 1;
        return a.compareTo(b);
      });

    final isGrid = widget.settings.appListGridView;
    final gridCols = widget.settings.appListGridColumns;
    final showHeaders = widget.settings.appListShowLetterHeaders;
    final showIcons = widget.settings.appListShowIcons;
    final plainIcons = widget.settings.plainAppIcons;

    // Compute accurate scroll offsets for jump list & flatten items for smooth virtualization
    _sectionOffsets.clear();
    final List<({String? letter, AppInfo? app, List<AppInfo>? gridRow})>
        flatItems = [];
    double offset = 0;
    for (final k in keys) {
      _sectionOffsets[k] = offset;
      if (!_searchMode && showHeaders) {
        flatItems.add((letter: k, app: null, gridRow: null));
        offset += 52.0; // 40px box + 6px top + 6px bottom margin
      }
      final items = grouped[k]!;
      if (isGrid) {
        for (int i = 0; i < items.length; i += gridCols) {
          final end =
              (i + gridCols < items.length) ? i + gridCols : items.length;
          flatItems
              .add((letter: null, app: null, gridRow: items.sublist(i, end)));
          offset += 96.0;
        }
      } else {
        for (final app in items) {
          flatItems.add((letter: null, app: app, gridRow: null));
          offset += 54.0;
        }
      }
    }

    final bgPath = widget.settings.startBackground;
    final useWallpaperBg = widget.settings.appListTransparentBg &&
        bgPath != null &&
        bgPath.isNotEmpty;
    final bgTintColor = useWallpaperBg
        ? widget.palette.background.withValues(
            alpha:
                (1.0 - widget.settings.appListBgTransparency).clamp(0.0, 1.0),
          )
        : widget.palette.background;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (useWallpaperBg) _buildWallpaper(bgPath),
        Container(
          color: bgTintColor,
          child: Column(
            children: [
              // Top rail: Back arrow + Search + Show Hidden Eye
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: _searchMode
                    ? Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              focusNode: _searchFocus,
                              style: const TextStyle(
                                color: Colors.black,
                                fontFamily: 'SegoeUI',
                                fontSize: 16,
                              ),
                              decoration: widget.palette.fieldDecoration(
                                hintText: 'search apps',
                                suffixIcon: IconButton(
                                  icon: const Icon(Icons.close,
                                      color: Colors.black54),
                                  onPressed: closeOverlays,
                                ),
                              ),
                              onChanged: (v) => setState(() => _query = v),
                              onSubmitted: (v) {
                                if (filtered.isNotEmpty) {
                                  widget.onLaunchApp(filtered.first);
                                } else if (v.trim().isNotEmpty) {
                                  widget.onSearchWeb(v.trim());
                                }
                              },
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          InkWell(
                            onTap: widget.onBackToStart,
                            customBorder: const CircleBorder(),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: widget.palette.foreground,
                                  width: 2,
                                ),
                              ),
                              child: Center(
                                child: SvgPicture.asset(
                                  'assets/custom_icons_8/appbar.arrow.left.svg',
                                  width: 16,
                                  height: 16,
                                  colorFilter: ColorFilter.mode(
                                    widget.palette.foreground,
                                    BlendMode.srcIn,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: SvgPicture.asset(
                              'assets/custom_icons_8/appbar.magnify.svg',
                              width: 22,
                              height: 22,
                              colorFilter: ColorFilter.mode(
                                widget.palette.foreground,
                                BlendMode.srcIn,
                              ),
                            ),
                            onPressed: focusSearch,
                          ),
                          IconButton(
                            tooltip: isGrid ? 'List view' : 'Grid view',
                            icon: isGrid
                                ? Icon(
                                    Icons.view_list,
                                    color: widget.palette.foreground,
                                    size: 22,
                                  )
                                : SvgPicture.asset(
                                    'assets/custom_icons_8/appbar.tiles.four.svg',
                                    width: 22,
                                    height: 22,
                                    colorFilter: ColorFilter.mode(
                                      widget.palette.foreground,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                            onPressed: () =>
                                widget.settings.setAppListGridView(!isGrid),
                          ),
                          if (hidden.isNotEmpty)
                            IconButton(
                              icon: SvgPicture.asset(
                                _showingHidden
                                    ? 'assets/custom_icons_8/appbar.eye.svg'
                                    : 'assets/custom_icons_8/appbar.eye.hide.svg',
                                width: 22,
                                height: 22,
                                colorFilter: ColorFilter.mode(
                                  widget.palette.foreground,
                                  BlendMode.srcIn,
                                ),
                              ),
                              onPressed: () => setState(
                                  () => _showingHidden = !_showingHidden),
                            ),
                        ],
                      ),
              ),

              Expanded(
                child: filtered.isEmpty && _query.isNotEmpty
                    ? Center(
                        child: InkWell(
                          onTap: () => widget.onSearchWeb(_query.trim()),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'no apps match "$_query"',
                                  style: TextStyle(
                                    fontFamily: 'SegoeUI',
                                    fontSize: 18,
                                    fontWeight: FontWeight.w300,
                                    color: widget.palette.foregroundSubtle,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'search the web for "$_query" →',
                                  style: TextStyle(
                                    fontFamily: 'SegoeUI',
                                    fontSize: 17,
                                    color: widget.palette.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        cacheExtent: 640.0,
                        addAutomaticKeepAlives: false,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: flatItems.length,
                        itemExtentBuilder: (idx, _) {
                          final entry = flatItems[idx];
                          if (entry.letter != null) return 52.0;
                          if (entry.gridRow != null) return 96.0;
                          return 54.0;
                        },
                        itemBuilder: (context, idx) {
                          final entry = flatItems[idx];
                          if (entry.letter != null) {
                            return Align(
                              alignment: Alignment.centerLeft,
                              child: GestureDetector(
                                onTap: () =>
                                    setState(() => _jumpGridOpen = true),
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  margin:
                                      const EdgeInsets.only(top: 6, bottom: 6),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: widget.palette.accent,
                                      width: 2,
                                    ),
                                  ),
                                  alignment: Alignment.bottomLeft,
                                  padding:
                                      const EdgeInsets.only(left: 5, bottom: 2),
                                  child: Text(
                                    entry.letter!,
                                    style: TextStyle(
                                      fontFamily: 'SegoeUI',
                                      fontSize: 22,
                                      fontWeight: FontWeight.w300,
                                      color: widget.palette.accent,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }
                          if (entry.gridRow != null) {
                            final rowApps = entry.gridRow!;
                            return RepaintBoundary(
                              child: SizedBox(
                                height: 96,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (int c = 0; c < gridCols; c++)
                                      Expanded(
                                        child: c < rowApps.length
                                            ? _AppGridCell(
                                                key: ValueKey(
                                                    rowApps[c].packageName),
                                                app: rowApps[c],
                                                iconProvider:
                                                    _providerForApp(rowApps[c]),
                                                palette: widget.palette,
                                                isHidden: hidden.contains(
                                                    rowApps[c].packageName),
                                                showIcon: showIcons,
                                                plainIcon: plainIcons,
                                                onTap: () => widget
                                                    .onLaunchApp(rowApps[c]),
                                                onLongPress: () => widget
                                                    .onLongPressApp(rowApps[c]),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }
                          final app = entry.app!;
                          return _AppListRow(
                            key: ValueKey(app.packageName),
                            app: app,
                            iconProvider: _providerForApp(app),
                            palette: widget.palette,
                            isHidden: hidden.contains(app.packageName),
                            showIcon: showIcons,
                            plainIcon: plainIcons,
                            onTap: () => widget.onLaunchApp(app),
                            onLongPress: () => widget.onLongPressApp(app),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),

        // Full-screen Jump List Grid
        if (_jumpGridOpen)
          _JumpListOverlay(
            palette: widget.palette,
            activeLetters: keys.toSet(),
            onSelectLetter: (letter) {
              setState(() => _jumpGridOpen = false);
              final target = _sectionOffsets[letter];
              if (target != null && _scrollController.hasClients) {
                _scrollController.jumpTo(
                  target.clamp(0.0, _scrollController.position.maxScrollExtent),
                );
              }
            },
            onDismiss: () => setState(() => _jumpGridOpen = false),
          ),
      ],
    );
  }

  Widget _buildWallpaper(String path) {
    final blurSigma = widget.settings.startBackgroundBlur * 22.0;
    final hasBlur = blurSigma > 0.2;
    final decodeW = hasBlur ? 540 : 1080;
    Widget img = path.startsWith('assets/')
        ? Image.asset(
            path,
            fit: BoxFit.cover,
            cacheWidth: decodeW,
            filterQuality: FilterQuality.low,
            gaplessPlayback: true,
          )
        : Image.file(
            File(path),
            fit: BoxFit.cover,
            cacheWidth: decodeW,
            filterQuality: FilterQuality.low,
            gaplessPlayback: true,
          );

    if (hasBlur) {
      final scaledSigma = blurSigma * 0.55;
      img = ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: scaledSigma, sigmaY: scaledSigma),
        child: img,
      );
    }

    return Positioned.fill(child: RepaintBoundary(child: img));
  }
}

class _AppGridCell extends StatelessWidget {
  final AppInfo app;
  final ImageProvider? iconProvider;
  final WP81Palette palette;
  final bool isHidden;
  final bool showIcon;
  final bool plainIcon;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _AppGridCell({
    super.key,
    required this.app,
    this.iconProvider,
    required this.palette,
    required this.isHidden,
    required this.showIcon,
    required this.plainIcon,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = plainIcon ? palette.foreground : Colors.white;
    final iconContent = app.isSystemApp
        ? SvgPicture.asset(
            systemSvgForPackage(app.packageName),
            colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
          )
        : (iconProvider != null
            ? Image(
                image: iconProvider!,
                gaplessPlayback: true,
                filterQuality: FilterQuality.low,
              )
            : SvgPicture.asset(
                'assets/custom_icons_8/appbar.app.svg',
                colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
              ));

    final cell = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showIcon)
            plainIcon
                ? SizedBox(
                    width: 48,
                    height: 48,
                    child: Padding(
                      padding: EdgeInsets.all(
                          app.isSystemApp || iconProvider == null ? 6 : 0),
                      child: iconContent,
                    ),
                  )
                : Container(
                    width: 52,
                    height: 52,
                    color: palette.accent,
                    padding: const EdgeInsets.all(10),
                    child: iconContent,
                  ),
          if (showIcon) const SizedBox(height: 5),
          Text(
            app.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 11.5,
              height: 1.1,
              fontWeight: FontWeight.w400,
              color: palette.foreground,
            ),
          ),
        ],
      ),
    );

    return TiltEffect(
      onTap: onTap,
      onLongPress: onLongPress,
      child: isHidden ? Opacity(opacity: 0.45, child: cell) : cell,
    );
  }
}

class _AppListRow extends StatelessWidget {
  final AppInfo app;
  final ImageProvider? iconProvider;
  final WP81Palette palette;
  final bool isHidden;
  final bool showIcon;
  final bool plainIcon;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _AppListRow({
    super.key,
    required this.app,
    this.iconProvider,
    required this.palette,
    required this.isHidden,
    required this.showIcon,
    required this.plainIcon,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = plainIcon ? palette.foreground : Colors.white;
    final iconContent = app.isSystemApp
        ? SvgPicture.asset(
            systemSvgForPackage(app.packageName),
            colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
          )
        : (iconProvider != null
            ? Image(
                image: iconProvider!,
                gaplessPlayback: true,
                filterQuality: FilterQuality.low,
              )
            : SvgPicture.asset(
                'assets/custom_icons_8/appbar.app.svg',
                colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
              ));

    final row = SizedBox(
      height: 54,
      child: Row(
        children: [
          if (showIcon) ...[
            plainIcon
                ? SizedBox(
                    width: 42,
                    height: 42,
                    child: Padding(
                      padding: EdgeInsets.all(
                          app.isSystemApp || iconProvider == null ? 5 : 0),
                      child: iconContent,
                    ),
                  )
                : Container(
                    width: 42,
                    height: 42,
                    color: palette.accent,
                    padding: const EdgeInsets.all(8),
                    child: iconContent,
                  ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Text(
              app.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 20,
                fontWeight: FontWeight.w300,
                color: palette.foreground,
              ),
            ),
          ),
        ],
      ),
    );

    return RepaintBoundary(
      child: TiltEffect(
        onTap: onTap,
        onLongPress: onLongPress,
        child: isHidden ? Opacity(opacity: 0.45, child: row) : row,
      ),
    );
  }
}

class _JumpListOverlay extends StatelessWidget {
  final WP81Palette palette;
  final Set<String> activeLetters;
  final ValueChanged<String> onSelectLetter;
  final VoidCallback onDismiss;

  const _JumpListOverlay({
    required this.palette,
    required this.activeLetters,
    required this.onSelectLetter,
    required this.onDismiss,
  });

  static const List<String> _alphabet = [
    '#',
    'a',
    'b',
    'c',
    'd',
    'e',
    'f',
    'g',
    'h',
    'i',
    'j',
    'k',
    'l',
    'm',
    'n',
    'o',
    'p',
    'q',
    'r',
    's',
    't',
    'u',
    'v',
    'w',
    'x',
    'y',
    'z',
  ];

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onDismiss,
      child: Container(
        color: palette.background.withValues(alpha: 0.95),
        padding: const EdgeInsets.all(24),
        child: Center(
          child: GridView.builder(
            shrinkWrap: true,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
            ),
            itemCount: _alphabet.length,
            itemBuilder: (context, idx) {
              final letter = _alphabet[idx];
              final active = activeLetters.contains(letter);
              return GestureDetector(
                onTap: active ? () => onSelectLetter(letter) : null,
                child: Container(
                  color: active ? palette.accent : palette.inactive,
                  alignment: Alignment.bottomLeft,
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 24,
                      fontWeight: FontWeight.w300,
                      color: active ? Colors.white : palette.foregroundSubtle,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
