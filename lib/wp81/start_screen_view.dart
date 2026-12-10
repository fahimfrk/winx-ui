import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/app_info.dart';
import 'live_tile_faces.dart';
import 'tile_packer.dart';
import 'widgets/metro_scroll_behavior.dart';
import 'widgets/metro_transitions.dart';
import 'widgets/tilt_effect.dart';
import 'wp81_palette.dart';
import 'wp81_settings.dart';

/// The Windows Phone 8.1 Start screen: vertically scrolling wall of live tiles.
class StartScreenView extends StatefulWidget {
  final WP81Settings settings;
  final WP81Palette palette;
  final List<AppInfo> apps;
  final LiveTileData liveData;
  final ValueChanged<Tile> onLaunchTile;
  final VoidCallback onOpenAppList;
  final VoidCallback onSwipeDownAtTop;
  final VoidCallback onSwipeUpAtBottom;
  final ValueChanged<Tile?> onEditingTileChanged;
  final ValueChanged<Tile> onRenameFolder;
  final VoidCallback? onMediaPrev;
  final VoidCallback? onMediaPlayPause;
  final VoidCallback? onMediaNext;
  final ValueChanged<Duration>? onMediaSeek;

  const StartScreenView({
    super.key,
    required this.settings,
    required this.palette,
    required this.apps,
    required this.liveData,
    required this.onLaunchTile,
    required this.onOpenAppList,
    required this.onSwipeDownAtTop,
    required this.onSwipeUpAtBottom,
    required this.onEditingTileChanged,
    required this.onRenameFolder,
    this.onMediaPrev,
    this.onMediaPlayPause,
    this.onMediaNext,
    this.onMediaSeek,
  });

  @override
  State<StartScreenView> createState() => StartScreenViewState();
}

class StartScreenViewState extends State<StartScreenView>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _viewportKey = GlobalKey();
  String? _editingTileId;
  String? _openFolderId;
  String? _resizingTileId;
  int _resizeStartCols = 1;
  int _resizeStartRows = 1;
  Offset _resizeDelta = Offset.zero;
  String? _draggingTileId;
  double _dragOriginLeft = 0;
  double _dragOriginTop = 0;
  Offset _dragDelta = Offset.zero;
  double _dragScrollAccumulated = 0;
  double _dragTileW = 0;
  double _dragTileH = 0;
  Ticker? _autoScrollTicker;
  Duration _lastAutoScrollElapsed = Duration.zero;
  double _autoScrollVelocity = 0;
  List<TilePlacement> _latestPlacements = const [];
  TileGridMetrics? _latestMetrics;
  bool _isPinching = false;
  final Set<int> _activePointers = {};

  bool get isEditMode => _editingTileId != null;

  void exitEditMode() {
    if (_editingTileId != null) {
      setState(() => _editingTileId = null);
      widget.onEditingTileChanged(null);
    }
  }

  bool get isFolderOpen => _openFolderId != null;

  void closeFolder() {
    if (_openFolderId != null) {
      setState(() => _openFolderId = null);
    }
  }

  void scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _stopAutoScroll();
    _autoScrollTicker?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _stopAutoScroll() {
    _autoScrollTicker?.stop();
    _lastAutoScrollElapsed = Duration.zero;
    _autoScrollVelocity = 0;
  }

  void _onAutoScrollTick(Duration elapsed) {
    if (!mounted || _draggingTileId == null || !_scrollController.hasClients) {
      _stopAutoScroll();
      return;
    }
    final dtMs = _lastAutoScrollElapsed == Duration.zero
        ? 16.0
        : ((elapsed - _lastAutoScrollElapsed).inMicroseconds / 1000.0).clamp(1.0, 50.0);
    _lastAutoScrollElapsed = elapsed;

    final oldOffset = _scrollController.offset;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final step = _autoScrollVelocity * (dtMs / 16.0);
    final nextOffset = (oldOffset + step).clamp(0.0, maxScroll);
    final delta = nextOffset - oldOffset;
    if (delta == 0) return;
    _scrollController.jumpTo(nextOffset);
    setState(() {
      _dragScrollAccumulated += delta;
      _dragDelta += Offset(0, delta);
    });
    final m = _latestMetrics;
    if (m != null) {
      final dragged = widget.settings.tiles
          .where((t) => t.id == _draggingTileId)
          .firstOrNull;
      if (dragged != null) {
        final cx = _dragOriginLeft + _dragDelta.dx + _dragTileW / 2;
        final cy = _dragOriginTop + _dragDelta.dy + _dragTileH / 2;
        _reorderDraggedTile(dragged, cx, cy, _latestPlacements, m);
      }
    }
  }

  void _updateAutoScroll(Offset globalPosition) {
    final box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !_scrollController.hasClients) {
      _stopAutoScroll();
      return;
    }
    final localY = box.globalToLocal(globalPosition).dy;
    final h = box.size.height;
    const edge = 72.0;
    double vel = 0;
    if (localY < edge) {
      final factor = ((edge - localY) / edge).clamp(0.15, 2.5);
      vel = -8.0 * factor;
    } else if (localY > h - edge) {
      final factor = ((localY - (h - edge)) / edge).clamp(0.15, 2.5);
      vel = 8.0 * factor;
    }
    _autoScrollVelocity = vel;
    if (vel == 0) {
      _stopAutoScroll();
    } else {
      _autoScrollTicker ??= createTicker(_onAutoScrollTick);
      if (!_autoScrollTicker!.isActive) {
        _lastAutoScrollElapsed = Duration.zero;
        _autoScrollTicker!.start();
      }
    }
  }

  AppInfo? _findApp(String packageName) {
    for (final a in widget.apps) {
      if (a.packageName == packageName) return a;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final tiles = widget.settings.tiles
        .where((t) =>
            !t.packageName.startsWith('system.') ||
            widget.settings.isBuiltInAppEnabled(t.packageName))
        .toList();
    final cols = widget.settings.columns;
    final bgPath = widget.settings.startBackground;
    final hasBg = bgPath != null && bgPath.isNotEmpty;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        if (_editingTileId != null) exitEditMode();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasBg) _buildWallpaper(bgPath),
          NotificationListener<OverscrollNotification>(
            onNotification: (n) {
              if (isEditMode) return false;
              if (n.overscroll < -16 &&
                  _scrollController.hasClients &&
                  _scrollController.offset <= 0) {
                widget.onSwipeDownAtTop();
              } else if (n.overscroll > 16 &&
                  _scrollController.hasClients &&
                  _scrollController.offset >=
                      _scrollController.position.maxScrollExtent) {
                widget.onSwipeUpAtBottom();
              }
              return false;
            },
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final metrics = TileGridMetrics.compute(width, cols);
                final placements = TilePacker.pack(tiles, cols);
                _latestMetrics = metrics;
                _latestPlacements = placements;
                final totalRows = TilePacker.totalRows(placements);

                // Inline folder band calculation
                TilePlacement? openFolderPlacement;
                List<TilePlacement> folderPlacements = [];
                double folderBandHeight = 0;
                if (_openFolderId != null) {
                  for (final p in placements) {
                    if (p.tile.id == _openFolderId) {
                      openFolderPlacement = p;
                      break;
                    }
                  }
                  if (openFolderPlacement != null) {
                    final children = (widget.settings.folders[_openFolderId!] ?? [])
                        .where((t) =>
                            !t.packageName.startsWith('system.') ||
                            widget.settings.isBuiltInAppEnabled(t.packageName))
                        .toList();
                    folderPlacements = TilePacker.pack(children, cols);
                    final fRows = TilePacker.totalRows(folderPlacements);
                    folderBandHeight =
                        52.0 + metrics.heightFor(fRows) + 20.0;
                  }
                }

                final int splitAfterRow = openFolderPlacement != null
                    ? openFolderPlacement.row + openFolderPlacement.rows
                    : 999999;

                final double gridHeight = metrics.heightFor(totalRows) +
                    (openFolderPlacement != null ? folderBandHeight + metrics.gap : 0) +
                    24.0;

                return Listener(
                  onPointerDown: (e) {
                    _activePointers.add(e.pointer);
                    if (isEditMode && _activePointers.length >= 2) {
                      setState(() {});
                    }
                  },
                  onPointerUp: (e) {
                    final wasMulti = _activePointers.length >= 2;
                    _activePointers.remove(e.pointer);
                    if (wasMulti && _activePointers.length < 2) {
                      setState(() {});
                    }
                  },
                  onPointerCancel: (e) {
                    final wasMulti = _activePointers.length >= 2;
                    _activePointers.remove(e.pointer);
                    if (wasMulti && _activePointers.length < 2) {
                      setState(() {});
                    }
                  },
                  child: SingleChildScrollView(
                    key: _viewportKey,
                    controller: _scrollController,
                    physics: (_draggingTileId != null ||
                            _resizingTileId != null ||
                            _isPinching ||
                            (isEditMode && _activePointers.length >= 2))
                        ? const NeverScrollableScrollPhysics()
                        : MetroScrollBehavior.smoothPhysics,
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      SizedBox(
                        width: width,
                        height: gridHeight < 120 ? 120 : gridHeight,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            for (final p in placements)
                              if (p.tile.id != _draggingTileId)
                                _buildPositionedTile(
                                  p,
                                  metrics,
                                  hasBg,
                                  p.row >= splitAfterRow
                                      ? folderBandHeight + metrics.gap
                                      : 0.0,
                                  placements,
                                ),
                            for (final p in placements)
                              if (p.tile.id == _draggingTileId)
                                _buildPositionedTile(
                                  p,
                                  metrics,
                                  hasBg,
                                  p.row >= splitAfterRow
                                      ? folderBandHeight + metrics.gap
                                      : 0.0,
                                  placements,
                                ),
                            if (openFolderPlacement != null)
                              Positioned(
                                left: 0,
                                right: 0,
                                top: metrics.yFor(splitAfterRow),
                                height: folderBandHeight,
                                child: _buildFolderBand(
                                  openFolderPlacement.tile,
                                  folderPlacements,
                                  metrics,
                                  hasBg,
                                  width,
                                ),
                              ),
                          ],
                        ),
                      ),
                      // App list arrow at the bottom of Start
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 8, 14, 28),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: isEditMode ? null : widget.onOpenAppList,
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: widget.palette.foreground
                                      .withValues(alpha: isEditMode ? 0.25 : 1.0),
                                  width: 2,
                                ),
                              ),
                              child: Center(
                                child: SvgPicture.asset(
                                  'assets/custom_icons_8/appbar.arrow.right.svg',
                                  width: 18,
                                  height: 18,
                                  colorFilter: ColorFilter.mode(
                                    widget.palette.foreground
                                        .withValues(alpha: isEditMode ? 0.25 : 1.0),
                                    BlendMode.srcIn,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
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

    return RepaintBoundary(child: img);
  }

  void _reorderDraggedTile(
    Tile draggedTile,
    double centerX,
    double centerY,
    List<TilePlacement> placements,
    TileGridMetrics m,
  ) {
    final visibleTiles = placements.map((p) => p.tile).toList();
    final fromVisibleIdx = visibleTiles.indexWhere((t) => t.id == draggedTile.id);
    if (fromVisibleIdx < 0) return;

    final curP = placements.firstWhere((p) => p.tile.id == draggedTile.id);
    final curCx = m.xFor(curP.col) + m.widthFor(curP.cols) / 2;
    final curCy = m.yFor(curP.row) + m.heightFor(curP.rows) / 2;
    final curDist = (centerX - curCx) * (centerX - curCx) +
        (centerY - curCy) * (centerY - curCy);

    int? bestVisibleIdx;
    double bestDist = curDist * 0.85; // 15% hysteresis prevents oscillation across any tile size

    final cols = widget.settings.columns;
    for (int i = 0; i < visibleTiles.length; i++) {
      if (i == fromVisibleIdx) continue;
      final candidate = List<Tile>.from(visibleTiles)
        ..removeAt(fromVisibleIdx)
        ..insert(i, draggedTile);
      final packed = TilePacker.pack(candidate, cols);
      final newP = packed.firstWhere((p) => p.tile.id == draggedTile.id);
      final newCx = m.xFor(newP.col) + m.widthFor(newP.cols) / 2;
      final newCy = m.yFor(newP.row) + m.heightFor(newP.rows) / 2;
      final dist = (centerX - newCx) * (centerX - newCx) +
          (centerY - newCy) * (centerY - newCy);
      if (dist < bestDist) {
        bestDist = dist;
        bestVisibleIdx = i;
      }
    }

    if (bestVisibleIdx == null) return;

    final targetTile = visibleTiles[bestVisibleIdx];
    final list = widget.settings.tiles;
    final fromIdx = list.indexWhere((t) => t.id == draggedTile.id);
    final toIdx = list.indexWhere((t) => t.id == targetTile.id);
    if (fromIdx < 0 || toIdx < 0 || fromIdx == toIdx) return;

    HapticFeedback.selectionClick();
    setState(() {
      final item = list.removeAt(fromIdx);
      list.insert(toIdx, item);
      for (int i = 0; i < list.length; i++) {
        list[i].index = i;
      }
    });
  }

  Widget _buildPositionedTile(
    TilePlacement p,
    TileGridMetrics m,
    bool hasBg,
    double extraY,
    List<TilePlacement> placements,
  ) {
    final tile = p.tile;
    final isEditing = _editingTileId == tile.id;
    final isDragging = _draggingTileId == tile.id;
    final isDimmedOther = _editingTileId != null && !isEditing;

    final packedLeft = m.xFor(p.col);
    final packedTop = m.yFor(p.row) + extraY;
    final left = isDragging ? _dragOriginLeft + _dragDelta.dx : packedLeft;
    final top = isDragging ? _dragOriginTop + _dragDelta.dy : packedTop;
    final w = m.widthFor(p.cols);
    final h = m.heightFor(p.rows);

    final folderChildren = tile.kind == TileKind.folder
        ? (widget.settings.folders[tile.id] ?? [])
        : const <Tile>[];

    return AnimatedPositioned(
      key: ValueKey(tile.id),
      duration: isDragging ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      left: left,
      top: top,
      width: w,
      height: h,
      child: _TurnstileTileWrapper(
        tileLeft: left,
        tileHeight: h,
        row: p.row,
        col: p.col,
        child: AnimatedScale(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutBack,
        scale: isDragging ? 1.07 : (isEditing ? 1.02 : 1.0),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: isDimmedOther ? 0.45 : 1.0,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  decoration: (isDragging || isEditing)
                      ? BoxDecoration(
                          borderRadius: widget.settings.roundedTiles
                              ? BorderRadius.circular(
                                  widget.settings.tileCornerRadius,
                                )
                              : null,
                          border: Border.all(
                            color: widget.palette.foreground.withValues(
                              alpha: isDragging ? 0.95 : 0.55,
                            ),
                            width: isDragging ? 2.5 : 1.5,
                          ),
                          boxShadow: isDragging
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.48),
                                    blurRadius: 16,
                                    spreadRadius: 2,
                                    offset: const Offset(0, 6),
                                  ),
                                ]
                              : null,
                        )
                      : null,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onScaleStart: isEditing
                        ? (details) {
                            HapticFeedback.lightImpact();
                            if (details.pointerCount >= 2) {
                              setState(() {
                                _isPinching = true;
                                _draggingTileId = null;
                                _resizingTileId = tile.id;
                                _resizeStartCols = tile.size.cols;
                                _resizeStartRows = tile.size.rows;
                              });
                            } else {
                              setState(() {
                                _isPinching = false;
                                _draggingTileId = tile.id;
                                _dragOriginLeft = packedLeft;
                                _dragOriginTop = packedTop;
                                _dragDelta = Offset.zero;
                                _dragScrollAccumulated = 0;
                                _dragTileW = w;
                                _dragTileH = h;
                              });
                            }
                          }
                        : null,
                    onScaleUpdate: isEditing
                        ? (details) {
                            if (details.pointerCount >= 2) {
                              if (!_isPinching) {
                                setState(() {
                                  _isPinching = true;
                                  _draggingTileId = null;
                                  _resizingTileId = tile.id;
                                  _resizeStartCols = tile.size.cols;
                                  _resizeStartRows = tile.size.rows;
                                });
                              }
                              final newCols = (_resizeStartCols * details.horizontalScale)
                                  .round()
                                  .clamp(1, widget.settings.columns);
                              final newRows = (_resizeStartRows * details.verticalScale)
                                  .round()
                                  .clamp(1, TileSize.maxRows);
                              if (newCols != tile.size.cols || newRows != tile.size.rows) {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  tile.size = TileSize.forSpan(newCols, newRows);
                                });
                              }
                            } else if (!_isPinching && _draggingTileId == tile.id) {
                              setState(() => _dragDelta += details.focalPointDelta);
                              _updateAutoScroll(details.focalPoint);
                              final cx = _dragOriginLeft + _dragDelta.dx + w / 2;
                              final cy = _dragOriginTop + _dragDelta.dy + h / 2;
                              _reorderDraggedTile(tile, cx, cy, placements, m);
                            }
                          }
                        : null,
                    onScaleEnd: isEditing
                        ? (_) {
                            _stopAutoScroll();
                            setState(() {
                              _isPinching = false;
                              _resizingTileId = null;
                              _draggingTileId = null;
                              _dragDelta = Offset.zero;
                              _dragScrollAccumulated = 0;
                            });
                            widget.settings.updateTiles(widget.settings.tiles);
                          }
                        : null,
                    child: TiltEffect(
                      enabled: !isEditing && widget.settings.animationsEnabled,
                      flatScale: widget.settings.animationScheme == 'win10',
                      onTap: () {
                        if (_editingTileId != null) {
                          if (_editingTileId == tile.id) {
                            const standardSizes = [
                              TileSize.small,
                              TileSize.smallWide,
                              TileSize.medium,
                            ];
                            final idx = standardSizes.indexOf(tile.size);
                            final nextSize = standardSizes[(idx + 1) % standardSizes.length];
                            HapticFeedback.selectionClick();
                            setState(() => tile.size = nextSize);
                            widget.settings.updateTiles(widget.settings.tiles);
                          } else {
                            HapticFeedback.selectionClick();
                            setState(() => _editingTileId = tile.id);
                            widget.onEditingTileChanged(tile);
                          }
                          return;
                        }
                        if (tile.kind == TileKind.folder) {
                          setState(() {
                            _openFolderId = _openFolderId == tile.id ? null : tile.id;
                          });
                        } else {
                          widget.onLaunchTile(tile);
                        }
                      },
                      onLongPressStart: (_) {
                        HapticFeedback.heavyImpact();
                        setState(() {
                          _editingTileId = tile.id;
                          _draggingTileId = tile.id;
                          _dragOriginLeft = packedLeft;
                          _dragOriginTop = packedTop;
                          _dragDelta = Offset.zero;
                          _dragScrollAccumulated = 0;
                          _dragTileW = w;
                          _dragTileH = h;
                        });
                        widget.onEditingTileChanged(tile);
                      },
                      onLongPressMoveUpdate: (details) {
                        setState(() {
                          _dragDelta = details.offsetFromOrigin +
                              Offset(0, _dragScrollAccumulated);
                        });
                        _updateAutoScroll(details.globalPosition);
                        final cx = _dragOriginLeft + _dragDelta.dx + w / 2;
                        final cy = _dragOriginTop + _dragDelta.dy + h / 2;
                        _reorderDraggedTile(tile, cx, cy, placements, m);
                      },
                      onLongPressEnd: (_) {
                        _stopAutoScroll();
                        setState(() {
                          _draggingTileId = null;
                          _dragDelta = Offset.zero;
                          _dragScrollAccumulated = 0;
                        });
                        widget.settings.updateTiles(widget.settings.tiles);
                      },
                      onLongPressCancel: () {
                        _stopAutoScroll();
                        setState(() {
                          _draggingTileId = null;
                          _dragDelta = Offset.zero;
                          _dragScrollAccumulated = 0;
                        });
                      },
                      child: LiveTileFace(
                        tile: tile,
                        palette: widget.palette,
                        liveData: widget.liveData,
                        appInfo: _findApp(tile.packageName),
                        folderChildren: folderChildren,
                        transparentForWallpaper: hasBg,
                        transparentBackground: widget.settings.transparentTiles,
                        transparentBorder: widget.settings.transparentTiles &&
                            widget.settings.transparentTileBorder,
                        transparentBorderBlur:
                            widget.settings.transparentTileBorderBlur,
                        showCounts: widget.settings.tileCounts,
                        dimOpacity: widget.settings.dimAllTiles
                            ? widget.settings.dimAmount
                            : 0.0,
                        cornerRadius: widget.settings.roundedTiles
                            ? widget.settings.tileCornerRadius
                            : 0.0,
                        plainAppIcons: widget.settings.plainAppIcons,
                        useIconColors: widget.settings.iconColorTiles,
                        onMediaPrev: isEditing ? null : widget.onMediaPrev,
                        onMediaPlayPause: isEditing ? null : widget.onMediaPlayPause,
                        onMediaNext: isEditing ? null : widget.onMediaNext,
                        onMediaSeek: isEditing ? null : widget.onMediaSeek,
                      ),
                    ),
                  ),
                ),
              ),
            if (_resizingTileId == tile.id)
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  color: widget.palette.background.withValues(alpha: 0.85),
                  child: Text(
                    '${tile.size.cols}×${tile.size.rows}',
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: widget.palette.foreground,
                    ),
                  ),
                ),
              ),
            if (isEditing) ...[
              // Unpin button (top-right)
              if (!tile.isBuiltIn && tile.packageName != 'system.settings')
                Positioned(
                  right: -8,
                  top: -8,
                  child: GestureDetector(
                    onTap: () {
                      widget.settings.unpinTile(tile.id);
                      exitEditMode();
                    },
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: widget.palette.background,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: widget.palette.foreground,
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        Icons.push_pin_outlined,
                        size: 14,
                        color: widget.palette.foreground,
                      ),
                    ),
                  ),
                ),
              // Drag-to-resize handle (bottom-right)
              Positioned(
                right: -10,
                bottom: -10,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) {
                    HapticFeedback.lightImpact();
                    setState(() {
                      _resizingTileId = tile.id;
                      _resizeStartCols = tile.size.cols;
                      _resizeStartRows = tile.size.rows;
                      _resizeDelta = Offset.zero;
                    });
                  },
                  onPanUpdate: (details) {
                    _resizeDelta += details.delta;
                    final step = m.cell + m.gap;
                    final newCols = (_resizeStartCols + (_resizeDelta.dx / step).round())
                        .clamp(1, widget.settings.columns);
                    final newRows = (_resizeStartRows + (_resizeDelta.dy / step).round())
                        .clamp(1, TileSize.maxRows);
                    if (newCols != tile.size.cols || newRows != tile.size.rows) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        tile.size = TileSize.forSpan(newCols, newRows);
                      });
                    }
                  },
                  onPanEnd: (_) {
                    setState(() => _resizingTileId = null);
                    widget.settings.updateTiles(widget.settings.tiles);
                  },
                  onPanCancel: () {
                    setState(() => _resizingTileId = null);
                    widget.settings.updateTiles(widget.settings.tiles);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: widget.palette.background,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: widget.palette.foreground,
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        Icons.open_in_full,
                        size: 13,
                        color: widget.palette.foreground,
                      ),
                    ),
                  ),
                ),
              ),
              // Move earlier / later arrows (left side)
              Positioned(
                left: -8,
                bottom: -8,
                child: GestureDetector(
                  onTap: () {
                    final list = List<Tile>.from(widget.settings.tiles);
                    final idx = list.indexWhere((t) => t.id == tile.id);
                    if (idx > 0) {
                      final item = list.removeAt(idx);
                      list.insert(idx - 1, item);
                      widget.settings.updateTiles(list);
                    }
                  },
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: widget.palette.background,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: widget.palette.foreground,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      Icons.arrow_upward,
                      size: 14,
                      color: widget.palette.foreground,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        ),
      ),
      ),
    );
  }

  Widget _buildFolderBand(
    Tile folder,
    List<TilePlacement> placements,
    TileGridMetrics m,
    bool hasBg,
    double width,
  ) {
    return Container(
      color: widget.palette.chrome.withValues(alpha: 0.92),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => widget.onRenameFolder(folder),
                  child: Text(
                    folder.label,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 20,
                      fontWeight: FontWeight.w300,
                      color: widget.palette.onChrome,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(Icons.close, color: widget.palette.onChrome, size: 20),
                  onPressed: closeFolder,
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                for (final p in placements)
                  Positioned(
                    left: m.xFor(p.col),
                    top: m.yFor(p.row),
                    width: m.widthFor(p.cols),
                    height: m.heightFor(p.rows),
                    child: TiltEffect(
                      enabled: !isEditMode && widget.settings.animationsEnabled,
                      flatScale: widget.settings.animationScheme == 'win10',
                      onTap: isEditMode ? null : () => widget.onLaunchTile(p.tile),
                      child: LiveTileFace(
                        tile: p.tile,
                        palette: widget.palette,
                        liveData: widget.liveData,
                        appInfo: _findApp(p.tile.packageName),
                        transparentForWallpaper: hasBg,
                        transparentBackground: widget.settings.transparentTiles,
                        transparentBorder: widget.settings.transparentTiles &&
                            widget.settings.transparentTileBorder,
                        transparentBorderBlur:
                            widget.settings.transparentTileBorderBlur,
                        showCounts: widget.settings.tileCounts,
                        dimOpacity: widget.settings.dimAllTiles
                            ? widget.settings.dimAmount
                            : 0.0,
                        cornerRadius: widget.settings.roundedTiles
                            ? widget.settings.tileCornerRadius
                            : 0.0,
                        plainAppIcons: widget.settings.plainAppIcons,
                        useIconColors: widget.settings.iconColorTiles,
                        onMediaPrev: isEditMode ? null : widget.onMediaPrev,
                        onMediaPlayPause: isEditMode ? null : widget.onMediaPlayPause,
                        onMediaNext: isEditMode ? null : widget.onMediaNext,
                        onMediaSeek: isEditMode ? null : widget.onMediaSeek,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Applies staggered WP 8.1 3D Turnstile rotation around the left screen edge
/// to individual Start tiles when transitioning to/from an app.
class _TurnstileTileWrapper extends StatelessWidget {
  final double tileLeft;
  final double tileHeight;
  final int row;
  final int col;
  final Widget child;

  const _TurnstileTileWrapper({
    required this.tileLeft,
    required this.tileHeight,
    required this.row,
    required this.col,
    required this.child,
  });

  static const Curve _enterCurve = Cubic(0.16, 1.0, 0.30, 1.0);
  static const Curve _exitCurve = Cubic(0.45, 0.0, 0.75, 0.25);

  @override
  Widget build(BuildContext context) {
    final scope = MetroTurnstileScope.maybeOf(context);
    if (scope == null ||
        !scope.enabled ||
        scope.scheme != MetroAnimationScheme.wp81) {
      return child;
    }

    return AnimatedBuilder(
      animation: scope.animation,
      child: RepaintBoundary(child: child),
      builder: (context, builtChild) {
        final raw = scope.animation.value;
        if (scope.isIncoming && raw >= 0.999) {
          return builtChild!;
        }

        final delay = (row * 0.032 + col * 0.014).clamp(0.0, 0.22);

        if (scope.isIncoming) {
          final start = 0.26 + delay * 0.40;
          final norm = ((raw - start) / (1.0 - start)).clamp(0.0, 1.0);
          final t = _enterCurve.transform(norm);
          if (t <= 0.001) return const SizedBox.shrink();

          final maxAngle = 76.0 * math.pi / 180.0;
          final angle = scope.forward
              ? (1.0 - t) * maxAngle
              : -(1.0 - t) * maxAngle;
          final m = Matrix4.identity()
            ..setEntry(3, 2, 0.0018)
            ..rotateY(angle);
          return Opacity(
            opacity: (t * 2.5).clamp(0.0, 1.0),
            child: Transform(
              origin: Offset(-tileLeft, tileHeight / 2),
              transform: m,
              child: builtChild,
            ),
          );
        } else {
          final exitRaw = (1.0 - raw).clamp(0.0, 1.0);
          final start = delay * 0.40;
          final norm = ((exitRaw - start) / 0.52).clamp(0.0, 1.0);
          final exitT = _exitCurve.transform(norm);
          if (exitT >= 0.999) return const SizedBox.shrink();

          final maxAngle = 80.0 * math.pi / 180.0;
          final angle = scope.forward ? -exitT * maxAngle : exitT * maxAngle;
          final m = Matrix4.identity()
            ..setEntry(3, 2, 0.0018)
            ..rotateY(angle);
          final opacity = exitT > 0.65
              ? (1.0 - (exitT - 0.65) / 0.35).clamp(0.0, 1.0)
              : 1.0;
          return Opacity(
            opacity: opacity,
            child: Transform(
              origin: Offset(-tileLeft, tileHeight / 2),
              transform: m,
              child: builtChild,
            ),
          );
        }
      },
    );
  }
}
