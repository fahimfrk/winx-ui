import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../../services/music_player_service.dart';
import '../../wp81/widgets/metro_controls.dart';
import '../../wp81/wp81_palette.dart';

/// WP8.1 Zune Music 6-section Panorama backed by [MusicPlayerService].
class ZuneApp extends StatefulWidget {
  final WP81Palette palette;
  final void Function(String? title, String? artist, bool playing)? onPlaybackChanged;

  const ZuneApp({super.key, required this.palette, this.onPlaybackChanged});

  @override
  State<ZuneApp> createState() => _ZuneAppState();
}

class _ZuneAppState extends State<ZuneApp> implements MetroBackHandler {
  final MusicPlayerService _music = MusicPlayerService.instance;
  final GlobalKey<MetroPanoramaState> _panoramaKey = GlobalKey();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _renameController = TextEditingController();
  final ScrollController _songsScrollCtrl = ScrollController();
  final Map<String, double> _letterOffsets = {};
  double? _dragSeekMs;
  String _query = '';
  String? _renamingPlaylistId;
  bool _gridView = false;
  bool _sortDescending = false;
  bool _jumpGridOpen = false;

  @override
  bool handleBack() {
    if (_jumpGridOpen) {
      setState(() => _jumpGridOpen = false);
      return true;
    }
    if (_renamingPlaylistId != null) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _renamingPlaylistId = null);
      return true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _music.addListener(_onMusicChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _music.ensureLibraryCache();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _renameController.dispose();
    _songsScrollCtrl.dispose();
    _music.removeListener(_onMusicChanged);
    super.dispose();
  }

  void _onMusicChanged() {
    if (!mounted) return;
    setState(() {});
    widget.onPlaybackChanged?.call(
      _music.nowPlayingTitle,
      _music.nowPlayingArtist,
      _music.isPlaying,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = WP81PaletteScope.maybeOf(context) ?? widget.palette;
    final tracks = _music.tracks;

    if (_music.isInitializingLibrary) {
      final total = _music.cacheTotal;
      final done = _music.cacheProgress;
      final progress = total > 0 ? (done / total).clamp(0.0, 1.0) : null;
      return Container(
        color: p.background,
        padding: const EdgeInsets.symmetric(horizontal: 28),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MUSIC',
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                color: p.accent,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'preparing your library...',
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 28,
                fontWeight: FontWeight.w300,
                color: p.foreground,
              ),
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: progress,
              backgroundColor: p.chrome,
              color: p.accent,
              minHeight: 4,
            ),
            const SizedBox(height: 10),
            Text(
              total > 0
                  ? 'caching album art ($done of $total songs)'
                  : 'scanning audio files...',
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 13,
                color: p.foregroundSubtle,
              ),
            ),
          ],
        ),
      );
    }

    final playlists = _music.playlists;
    return MetroPanorama(
      key: _panoramaKey,
      title: 'music',
      sections: [
        'now playing',
        'songs',
        'playlists',
        for (final pl in playlists) pl.name.toLowerCase(),
      ],
      palette: p,
      children: [
        _buildNowPlaying(p),
        _buildSongs(p, tracks),
        _buildPlaylists(p, tracks),
        for (final pl in playlists) _buildPlaylistTab(p, pl, tracks),
      ],
    );
  }

  Widget _buildNowPlaying(WP81Palette p) {
    final t = _music.currentTrack;
    final playing = _music.isPlaying;
    final durMs = _music.duration.inMilliseconds;
    final maxMs = durMs > 0 ? durMs.toDouble() : 1.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Container(
          width: 180,
          height: 180,
          color: p.accent,
          alignment: Alignment.center,
          child: _music.currentThumbnail != null
              ? Image.memory(
                  _music.currentThumbnail!,
                  width: 180,
                  height: 180,
                  fit: BoxFit.cover,
                )
              : const Icon(Icons.music_note, size: 72, color: Colors.white),
        ),
        const SizedBox(height: 16),
        Text(
          t?.title ?? 'Nothing playing',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontFamily: 'SegoeUI', fontSize: 26, fontWeight: FontWeight.w300, color: p.foreground),
        ),
        Text(
          t?.artist ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontFamily: 'SegoeUI', fontSize: 16, color: p.accent),
        ),
        if (t != null && t.album.isNotEmpty)
          Text(
            t.album,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'SegoeUI', fontSize: 13, color: p.foregroundSubtle),
          ),
        if (_music.activePlaylist != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Text(
                  'playlist: ${_music.activePlaylist!.name} (${_music.queueTracks.length})',
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.accent,
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _music.playLibraryIndex(0),
                  child: Text(
                    'all songs',
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 12,
                      decoration: TextDecoration.underline,
                      color: p.foregroundSubtle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        ValueListenableBuilder<Duration>(
          valueListenable: _music.positionNotifier,
          builder: (_, pos, __) {
            final rawPosMs = _dragSeekMs ?? pos.inMilliseconds.toDouble();
            final posMs = rawPosMs.clamp(0.0, maxMs);
            final displayPos = Duration(milliseconds: posMs.round());
            return Column(
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    activeTrackColor: p.accent,
                    inactiveTrackColor: p.chrome,
                    thumbColor: p.foreground,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                  ),
                  child: Slider(
                    value: posMs,
                    min: 0.0,
                    max: maxMs,
                    onChanged: durMs > 0
                        ? (v) => setState(() => _dragSeekMs = v)
                        : null,
                    onChangeEnd: durMs > 0
                        ? (v) {
                            setState(() => _dragSeekMs = null);
                            _music.seek(Duration(milliseconds: v.round()));
                          }
                        : null,
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      MusicPlayerService.formatDuration(displayPos),
                      style: TextStyle(fontFamily: 'SegoeUI', fontSize: 12, color: p.foregroundSubtle),
                    ),
                    Text(
                      MusicPlayerService.formatDuration(_music.duration),
                      style: TextStyle(fontFamily: 'SegoeUI', fontSize: 12, color: p.foregroundSubtle),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            IconButton(icon: Icon(Icons.skip_previous, size: 36, color: p.foreground), onPressed: _music.prev),
            const SizedBox(width: 12),
            IconButton(
              icon: Icon(_playingIcon(playing), size: 48, color: p.accent),
              onPressed: _music.togglePlayPause,
            ),
            const SizedBox(width: 12),
            IconButton(icon: Icon(Icons.skip_next, size: 36, color: p.foreground), onPressed: _music.next),
            const Spacer(),
            if (t != null)
              IconButton(
                icon: Icon(
                  _music.playlists.any((pl) => pl.trackIds.contains(t.id))
                      ? Icons.favorite
                      : Icons.favorite_border,
                  size: 28,
                  color: _music.playlists.any((pl) => pl.trackIds.contains(t.id))
                      ? p.accent
                      : p.foregroundSubtle,
                ),
                tooltip: 'add to playlist',
                onPressed: () => _openAddToPlaylistDialog(p, t),
              ),
          ],
        ),
      ],
    );
  }

  IconData _playingIcon(bool playing) =>
      playing ? Icons.pause_circle_outline : Icons.play_circle_outline;

  static String _letterFor(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return '#';
    final first = trimmed[0].toUpperCase();
    return RegExp(r'[A-Z]').hasMatch(first) ? first : '#';
  }

  Widget _buildSongs(WP81Palette p, List<ZuneTrack> tracks) {
    final q = _query.trim().toLowerCase();
    final filtered = <({int index, ZuneTrack track})>[];
    for (int i = 0; i < tracks.length; i++) {
      final t = tracks[i];
      if (q.isEmpty ||
          t.title.toLowerCase().contains(q) ||
          t.artist.toLowerCase().contains(q) ||
          t.album.toLowerCase().contains(q)) {
        filtered.add((index: i, track: t));
      }
    }

    // Sort alphabetically by track title (A-Z or Z-A).
    filtered.sort((a, b) {
      final cmp = a.track.title.toLowerCase().compareTo(b.track.title.toLowerCase());
      return _sortDescending ? -cmp : cmp;
    });

    // Group by alphabet letter when not searching.
    final grouped = <String, List<({int index, ZuneTrack track})>>{};
    for (final entry in filtered) {
      final key = _letterFor(entry.track.title);
      grouped.putIfAbsent(key, () => []).add(entry);
    }
    final keys = grouped.keys.toList()
      ..sort((a, b) {
        if (a == '#') return _sortDescending ? 1 : -1;
        if (b == '#') return _sortDescending ? -1 : 1;
        return _sortDescending ? b.compareTo(a) : a.compareTo(b);
      });

    const gridCols = 3;
    _letterOffsets.clear();
    final List<({String? letter, ({int index, ZuneTrack track})? song, List<({int index, ZuneTrack track})>? gridRow})>
        flatItems = [];
    double offset = 0;

    if (q.isNotEmpty) {
      if (_gridView) {
        for (int i = 0; i < filtered.length; i += gridCols) {
          final end =
              (i + gridCols < filtered.length) ? i + gridCols : filtered.length;
          flatItems.add((letter: null, song: null, gridRow: filtered.sublist(i, end)));
        }
      } else {
        for (final entry in filtered) {
          flatItems.add((letter: null, song: entry, gridRow: null));
        }
      }
    } else {
      for (final k in keys) {
        _letterOffsets[k] = offset;
        flatItems.add((letter: k, song: null, gridRow: null));
        offset += 50.0; // 38px box + 6px top + 6px bottom
        final items = grouped[k]!;
        if (_gridView) {
          for (int i = 0; i < items.length; i += gridCols) {
            final end = (i + gridCols < items.length) ? i + gridCols : items.length;
            flatItems.add((letter: null, song: null, gridRow: items.sublist(i, end)));
            offset += 144.0;
          }
        } else {
          for (final entry in items) {
            flatItems.add((letter: null, song: entry, gridRow: null));
            final isCurr = entry.track.id == _music.currentTrack?.id;
            offset += isCurr ? 122.0 : 74.0;
          }
        }
      }
    }

    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: p.chrome,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: p.foreground.withValues(alpha: 0.08),
                        ),
                      ),
                      child: TextField(
                        controller: _searchController,
                        style: TextStyle(
                          color: p.foreground,
                          fontFamily: 'SegoeUI',
                          fontSize: 15,
                        ),
                        cursorColor: p.accent,
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 11),
                          hintText: 'search songs, artists, albums',
                          hintStyle: TextStyle(
                            color: p.foregroundSubtle,
                            fontFamily: 'SegoeUI',
                            fontSize: 14,
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: p.foregroundSubtle,
                          ),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: p.foregroundSubtle,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _query = '');
                                  },
                                )
                              : null,
                        ),
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() => _sortDescending = !_sortDescending),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: p.chrome,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: p.foreground.withValues(alpha: 0.08),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _sortDescending ? 'Z–A' : 'A–Z',
                        style: TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: p.accent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() => _gridView = !_gridView),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: p.chrome,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: p.foreground.withValues(alpha: 0.08),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        _gridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
                        size: 20,
                        color: p.foreground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'no songs match "$_query"',
                        style: TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 16,
                          color: p.foregroundSubtle,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _songsScrollCtrl,
                      padding: EdgeInsets.only(
                        bottom: _music.currentTrack != null ? 104 : 8,
                      ),
                      physics: const ClampingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      addAutomaticKeepAlives: false,
                      addRepaintBoundaries: false,
                      itemCount: flatItems.length,
                      cacheExtent: 480.0,
                      itemBuilder: (_, idx) {
                        final item = flatItems[idx];
                        if (item.letter != null) {
                          return GestureDetector(
                            onTap: () => setState(() => _jumpGridOpen = true),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    color: p.accent,
                                    alignment: Alignment.bottomLeft,
                                    padding: const EdgeInsets.fromLTRB(6, 0, 0, 3),
                                    child: Text(
                                      item.letter!,
                                      style: const TextStyle(
                                        fontFamily: 'SegoeUI',
                                        fontSize: 20,
                                        fontWeight: FontWeight.w400,
                                        color: Colors.white,
                                        height: 1.0,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                        if (item.gridRow != null) {
                          return _SongGridRow(
                            entries: item.gridRow!,
                            cols: gridCols,
                            music: _music,
                            palette: p,
                            onTap: (entry) => _music.playLibraryIndex(entry.index),
                          );
                        }
                        final entry = item.song!;
                        final t = entry.track;
                        final isCurrent = t.id == _music.currentTrack?.id;
                        final active = isCurrent && _music.isPlaying;
                        return _SongListRow(
                          key: ValueKey(t.id),
                          track: t,
                          isCurrent: isCurrent,
                          active: active,
                          music: _music,
                          palette: p,
                          onTap: () => _music.playLibraryIndex(entry.index),
                          onFavorite: () => _openAddToPlaylistDialog(p, t),
                        );
                      },
                    ),
            ),
          ],
        ),
        if (_music.currentTrack != null && !_jumpGridOpen)
          Positioned(
            left: 0,
            right: 0,
            bottom: 8,
            child: _buildFloatingMiniPlayer(p),
          ),
        if (_jumpGridOpen) _buildJumpGridOverlay(p, keys),
      ],
    );
  }

  Widget _buildFloatingMiniPlayer(WP81Palette p) {
    final t = _music.currentTrack;
    if (t == null) return const SizedBox.shrink();
    final playing = _music.isPlaying;
    final durMs = _music.duration.inMilliseconds;
    final maxMs = durMs > 0 ? durMs.toDouble() : 1.0;
    final provider = _music.cachedImageProvider(t.id);

    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
        decoration: BoxDecoration(
          color: p.chrome,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: p.accent.withValues(alpha: 0.45),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.32),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _panoramaKey.currentState?.jumpToSection(0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        clipBehavior: Clip.hardEdge,
                        child: Container(
                          width: 38,
                          height: 38,
                          color: p.accent,
                          alignment: Alignment.center,
                          child: provider != null
                              ? Image(
                                  image: provider,
                                  width: 38,
                                  height: 38,
                                  gaplessPlayback: true,
                                  filterQuality: FilterQuality.low,
                                  fit: BoxFit.cover,
                                )
                              : const Icon(
                                  Icons.music_note,
                                  size: 20,
                                  color: Colors.white,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _panoramaKey.currentState?.jumpToSection(0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.foreground,
                          ),
                        ),
                        Text(
                          t.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 11.5,
                            color: p.foregroundSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  icon: Icon(
                    Icons.skip_previous_rounded,
                    size: 24,
                    color: p.foreground,
                  ),
                  onPressed: _music.prev,
                ),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  icon: Icon(
                    playing
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_filled,
                    size: 32,
                    color: p.accent,
                  ),
                  onPressed: _music.togglePlayPause,
                ),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  icon: Icon(
                    Icons.skip_next_rounded,
                    size: 24,
                    color: p.foreground,
                  ),
                  onPressed: _music.next,
                ),
              ],
            ),
            ValueListenableBuilder<Duration>(
              valueListenable: _music.positionNotifier,
              builder: (_, pos, __) {
                final rawPosMs = _dragSeekMs ?? pos.inMilliseconds.toDouble();
                final posMs = rawPosMs.clamp(0.0, maxMs);
                return SizedBox(
                  height: 22,
                  child: Row(
                    children: [
                      Text(
                        MusicPlayerService.formatDuration(
                          Duration(milliseconds: posMs.round()),
                        ),
                        style: TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 10.5,
                          color: p.foregroundSubtle,
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: WavySeekBar(
                            value: maxMs > 0 ? (posMs / maxMs).clamp(0.0, 1.0) : 0.0,
                            isPlaying: playing,
                            activeColor: p.accent,
                            inactiveColor: p.foreground.withValues(alpha: 0.18),
                            enabled: durMs > 0,
                            onChanged: (frac) =>
                                setState(() => _dragSeekMs = frac * maxMs),
                            onChangeEnd: (frac) {
                              setState(() => _dragSeekMs = null);
                              _music.seek(
                                Duration(milliseconds: (frac * maxMs).round()),
                              );
                            },
                          ),
                        ),
                      ),
                      Text(
                        MusicPlayerService.formatDuration(_music.duration),
                        style: TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 10.5,
                          color: p.foregroundSubtle,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJumpGridOverlay(WP81Palette p, List<String> activeLetters) {
    final allLetters = [
      '#',
      for (int c = 65; c <= 90; c++) String.fromCharCode(c),
    ];
    final activeSet = activeLetters.toSet();
    return Positioned.fill(
      child: GestureDetector(
        onTap: () => setState(() => _jumpGridOpen = false),
        child: Container(
          color: p.background.withValues(alpha: 0.96),
          padding: const EdgeInsets.all(16),
          alignment: Alignment.center,
          child: GridView.builder(
            shrinkWrap: true,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.3,
            ),
            itemCount: allLetters.length,
            itemBuilder: (_, idx) {
              final letter = allLetters[idx];
              final hasSongs = activeSet.contains(letter);
              return GestureDetector(
                onTap: hasSongs
                    ? () {
                        setState(() => _jumpGridOpen = false);
                        final target = _letterOffsets[letter];
                        if (target != null && _songsScrollCtrl.hasClients) {
                          final maxScroll =
                              _songsScrollCtrl.position.maxScrollExtent;
                          _songsScrollCtrl.jumpTo(target.clamp(0.0, maxScroll));
                        }
                      }
                    : null,
                child: Container(
                  color: hasSongs ? p.accent : p.chrome,
                  alignment: Alignment.bottomLeft,
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 22,
                      fontWeight: FontWeight.w400,
                      color: hasSongs
                          ? Colors.white
                          : p.foregroundSubtle.withValues(alpha: 0.35),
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

  Widget _buildPlaylists(WP81Palette p, List<ZuneTrack> tracks) {
    final playlists = _music.playlists;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: () => _openCreatePlaylistDialog(p),
              icon: const Icon(Icons.playlist_add, color: Colors.white),
              label: const Text(
                'create playlist',
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: TextButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: Colors.white,
                shape: const RoundedRectangleBorder(),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
        ),
        if (_renamingPlaylistId != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.chrome,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.accent, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'rename playlist',
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: p.accent,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _renameController,
                  style: TextStyle(
                    color: p.foreground,
                    fontFamily: 'SegoeUI',
                    fontSize: 15,
                  ),
                  cursorColor: p.accent,
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    filled: true,
                    fillColor: p.background,
                    hintText: 'playlist name',
                    hintStyle: TextStyle(
                      color: p.foregroundSubtle,
                      fontFamily: 'SegoeUI',
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(
                        color: p.foreground.withValues(alpha: 0.16),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: p.accent, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        setState(() => _renamingPlaylistId = null);
                      },
                      child: Text(
                        'cancel',
                        style: TextStyle(color: p.foregroundSubtle),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        final id = _renamingPlaylistId!;
                        final newName = _renameController.text;
                        FocusManager.instance.primaryFocus?.unfocus();
                        setState(() => _renamingPlaylistId = null);
                        _music.renamePlaylist(id, newName);
                      },
                      style: TextButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text('save'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        Expanded(
          child: playlists.isEmpty
              ? Center(
                  child: Text(
                    'no playlists yet\ntap create playlist to select songs',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 16,
                      color: p.foregroundSubtle,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: playlists.length,
                  itemBuilder: (_, idx) {
                    final pl = playlists[idx];
                    final isActive = _music.activePlaylistId == pl.id;
                    return InkWell(
                      onTap: () => _panoramaKey.currentState?.jumpToSection(3 + idx),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.chrome,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isActive
                                ? p.accent
                                : p.foreground.withValues(alpha: 0.14),
                            width: isActive ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                width: 48,
                                height: 48,
                                color: p.accent.withValues(alpha: 0.2),
                                child: pl.imagePath != null &&
                                        File(pl.imagePath!).existsSync()
                                    ? Image.file(
                                        File(pl.imagePath!),
                                        fit: BoxFit.cover,
                                        cacheWidth: 160,
                                        errorBuilder: (_, __, ___) => Icon(
                                          Icons.queue_music,
                                          color: p.accent,
                                          size: 26,
                                        ),
                                      )
                                    : Icon(
                                        Icons.queue_music,
                                        color: p.accent,
                                        size: 26,
                                      ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pl.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'SegoeUI',
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: isActive ? p.accent : p.onChrome,
                                    ),
                                  ),
                                  Text(
                                    '${pl.trackIds.length} ${pl.trackIds.length == 1 ? 'song' : 'songs'}${isActive ? ' • active' : ''}',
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
                              tooltip: 'Edit songs',
                              icon: Icon(Icons.edit_outlined, color: p.foreground),
                              onPressed: () =>
                                  _openPlaylistEditor(p, tracks, existing: pl),
                            ),
                            PopupMenuButton<String>(
                              icon: Icon(Icons.more_vert, color: p.foreground),
                              color: p.chrome,
                              onSelected: (action) {
                                if (action == 'play') {
                                  _music.playPlaylist(pl.id);
                                } else if (action == 'edit') {
                                  _openPlaylistEditor(p, tracks, existing: pl);
                                } else if (action == 'rename') {
                                  setState(() {
                                    _renamingPlaylistId = pl.id;
                                    _renameController.text = pl.name;
                                  });
                                } else if (action == 'delete') {
                                  _music.deletePlaylist(pl.id);
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'play',
                                  child: Text('Play', style: TextStyle(color: p.onChrome)),
                                ),
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Select songs', style: TextStyle(color: p.onChrome)),
                                ),
                                PopupMenuItem(
                                  value: 'rename',
                                  child: Text('Rename', style: TextStyle(color: p.onChrome)),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete', style: TextStyle(color: p.onChrome)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildPlaylistTab(
    WP81Palette p,
    ZunePlaylist pl,
    List<ZuneTrack> allTracks,
  ) {
    final trackMap = {for (final t in allTracks) t.id: t};
    final plTracks = <ZuneTrack>[
      for (final id in pl.trackIds)
        if (trackMap.containsKey(id)) trackMap[id]!,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 56,
                height: 56,
                color: p.accent.withValues(alpha: 0.2),
                child: pl.imagePath != null && File(pl.imagePath!).existsSync()
                    ? Image.file(
                        File(pl.imagePath!),
                        fit: BoxFit.cover,
                        cacheWidth: 160,
                        errorBuilder: (_, __, ___) =>
                            Icon(Icons.queue_music, color: p.accent, size: 28),
                      )
                    : Icon(Icons.queue_music, color: p.accent, size: 28),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${plTracks.length} ${plTracks.length == 1 ? 'song' : 'songs'}',
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: p.accent,
                    ),
                  ),
                  if (pl.note.isNotEmpty)
                    Text(
                      pl.note,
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
            if (plTracks.isNotEmpty)
              IconButton(
                icon: Icon(Icons.play_arrow_rounded, size: 32, color: p.accent),
                onPressed: () => _music.playPlaylist(pl.id),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: plTracks.isEmpty
              ? Center(
                  child: Text(
                    'no songs in this playlist yet\ntap ♥ on now playing to add songs',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 15,
                      color: p.foregroundSubtle,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: plTracks.length,
                  itemBuilder: (_, idx) {
                    final t = plTracks[idx];
                    final isCurrent = _music.currentTrack?.id == t.id;
                    return InkWell(
                      onTap: () => _music.playPlaylist(pl.id, startIndex: idx),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? p.accent.withValues(alpha: 0.14)
                              : p.chrome,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isCurrent
                                ? p.accent
                                : p.foreground.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'SegoeUI',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: isCurrent ? p.accent : p.foreground,
                                    ),
                                  ),
                                  Text(
                                    t.artist,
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
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: p.foregroundSubtle,
                              ),
                              onPressed: () =>
                                  _music.toggleTrackInPlaylist(pl.id, t.id),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<String?> _cropAndSavePlaylistImage(String sourcePath) async {
    try {
      final bytes = await File(sourcePath).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final src = frame.image;

      const int outSize = 256;
      final side = math.min(src.width, src.height).toDouble();
      final left = (src.width - side) / 2.0;
      final top = (src.height - side) / 2.0;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        src,
        Rect.fromLTWH(left, top, side, side),
        Rect.fromLTWH(0, 0, outSize.toDouble(), outSize.toDouble()),
        Paint()..filterQuality = FilterQuality.medium,
      );
      final picture = recorder.endRecording();
      final cropped = await picture.toImage(outSize, outSize);
      final pngBytes = await cropped.toByteData(format: ui.ImageByteFormat.png);

      src.dispose();
      cropped.dispose();
      picture.dispose();
      codec.dispose();

      if (pngBytes == null) return null;

      final docsDir = await getApplicationDocumentsDirectory();
      final coversDir = Directory('${docsDir.path}/playlist_covers');
      if (!await coversDir.exists()) {
        await coversDir.create(recursive: true);
      }
      final outFile = File(
        '${coversDir.path}/cover_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await outFile.writeAsBytes(pngBytes.buffer.asUint8List(), flush: true);
      return outFile.path;
    } catch (_) {
      return null;
    }
  }

  Future<void> _openCreatePlaylistDialog(WP81Palette p) async {
    final nameCtrl = TextEditingController(
      text: 'Playlist ${_music.playlists.length + 1}',
    );
    final noteCtrl = TextEditingController();
    String? imagePath;
    bool processingImage = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: p.background,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: p.accent, width: 2),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'create playlist',
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 22,
                    fontWeight: FontWeight.w300,
                    color: p.foreground,
                  ),
                ),
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: processingImage
                      ? null
                      : () async {
                          final picked = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                            maxWidth: 512,
                            maxHeight: 512,
                            imageQuality: 85,
                          );
                          if (picked == null) return;
                          setModalState(() => processingImage = true);
                          final croppedPath =
                              await _cropAndSavePlaylistImage(picked.path);
                          if (ctx.mounted) {
                            setModalState(() {
                              processingImage = false;
                              imagePath = croppedPath ?? picked.path;
                            });
                          }
                        },
                  child: Container(
                    height: 96,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: p.chrome,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: p.foreground.withValues(alpha: 0.14),
                      ),
                    ),
                    child: processingImage
                        ? Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: p.accent,
                              ),
                            ),
                          )
                        : imagePath != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(9),
                                child: Image.file(
                                  File(imagePath!),
                                  fit: BoxFit.cover,
                                  cacheWidth: 256,
                                ),
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_photo_alternate_outlined,
                                      color: p.accent, size: 28),
                                  const SizedBox(height: 4),
                                  Text(
                                    'tap to pick cover image from gallery',
                                    style: TextStyle(
                                      fontFamily: 'SegoeUI',
                                      fontSize: 12,
                                      color: p.foregroundSubtle,
                                    ),
                                  ),
                                ],
                              ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  style: const TextStyle(
                    color: Colors.black,
                    fontFamily: 'SegoeUI',
                  ),
                  decoration: p.fieldDecoration(hintText: 'playlist name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  style: const TextStyle(
                    color: Colors.black,
                    fontFamily: 'SegoeUI',
                  ),
                  decoration: p.fieldDecoration(hintText: 'note (optional)'),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text('cancel',
                          style: TextStyle(color: p.foregroundSubtle)),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: processingImage
                          ? null
                          : () {
                              final name = nameCtrl.text;
                              final note = noteCtrl.text;
                              final img = imagePath;
                              Navigator.of(ctx).pop();
                              _music.createPlaylist(
                                name,
                                const [],
                                note: note,
                                imagePath: img,
                              );
                            },
                      style: TextButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: Colors.white,
                        shape: const RoundedRectangleBorder(),
                      ),
                      child: const Text('create'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    Future.delayed(const Duration(milliseconds: 350), () {
      nameCtrl.dispose();
      noteCtrl.dispose();
    });
  }

  Future<void> _openAddToPlaylistDialog(WP81Palette p, ZuneTrack track) async {
    final playlists = _music.playlists;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: p.background,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: p.accent, width: 2),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'add to playlist',
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 20,
                    fontWeight: FontWeight.w300,
                    color: p.foreground,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 13,
                    color: p.foregroundSubtle,
                  ),
                ),
                const SizedBox(height: 12),
                if (playlists.isEmpty)
                  Text(
                    'no playlists yet — create one in the playlists tab first.',
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 14,
                      color: p.foregroundSubtle,
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: playlists.length,
                      itemBuilder: (_, idx) {
                        final pl = playlists[idx];
                        final added = pl.trackIds.contains(track.id);
                        return CheckboxListTile(
                          value: added,
                          activeColor: p.accent,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            pl.name,
                            style: TextStyle(
                              fontFamily: 'SegoeUI',
                              fontSize: 15,
                              color: p.foreground,
                            ),
                          ),
                          subtitle: Text(
                            '${pl.trackIds.length} songs',
                            style: TextStyle(
                              fontFamily: 'SegoeUI',
                              fontSize: 12,
                              color: p.foregroundSubtle,
                            ),
                          ),
                          onChanged: (_) async {
                            await _music.toggleTrackInPlaylist(pl.id, track.id);
                            setModalState(() {});
                          },
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text('done', style: TextStyle(color: p.accent)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _renamePlaylistDialog(WP81Palette p, ZunePlaylist pl) async {
    final ctrl = TextEditingController(text: pl.name);
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: p.background,
        shape: RoundedRectangleBorder(side: BorderSide(color: p.accent, width: 2)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'rename playlist',
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 20,
                  fontWeight: FontWeight.w300,
                  color: p.foreground,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                style: const TextStyle(color: Colors.black, fontFamily: 'SegoeUI'),
                decoration: p.fieldDecoration(hintText: 'playlist name'),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      Navigator.of(ctx).pop();
                    },
                    child: Text('cancel', style: TextStyle(color: p.foregroundSubtle)),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () {
                      final newName = ctrl.text;
                      FocusManager.instance.primaryFocus?.unfocus();
                      Navigator.of(ctx).pop();
                      _music.renamePlaylist(pl.id, newName);
                    },
                    style: TextButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: Colors.white,
                      shape: const RoundedRectangleBorder(),
                    ),
                    child: const Text('save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    Future.delayed(const Duration(milliseconds: 350), ctrl.dispose);
  }

  Future<void> _openPlaylistEditor(
    WP81Palette p,
    List<ZuneTrack> tracks, {
    ZunePlaylist? existing,
  }) async {
    final nameCtrl = TextEditingController(
      text: existing?.name ?? 'Playlist ${_music.playlists.length + 1}',
    );
    final selectedIds = <String>{
      if (existing != null) ...existing.trackIds,
    };
    String filter = '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = filter.trim().toLowerCase();
          final shown = q.isEmpty
              ? tracks
              : tracks
                  .where((t) =>
                      t.title.toLowerCase().contains(q) ||
                      t.artist.toLowerCase().contains(q))
                  .toList();

          return Dialog(
            backgroundColor: p.background,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: p.accent, width: 2),
            ),
            child: SizedBox(
              width: double.maxFinite,
              height: 480,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      existing == null ? 'new playlist' : 'edit playlist',
                      style: TextStyle(
                        fontFamily: 'SegoeUI',
                        fontSize: 22,
                        fontWeight: FontWeight.w300,
                        color: p.foreground,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: nameCtrl,
                      style: const TextStyle(color: Colors.black, fontFamily: 'SegoeUI'),
                      decoration: p.fieldDecoration(hintText: 'playlist name'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      style: const TextStyle(color: Colors.black, fontFamily: 'SegoeUI', fontSize: 14),
                      decoration: p.fieldDecoration(hintText: 'filter songs'),
                      onChanged: (v) => setModalState(() => filter = v),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          '${selectedIds.length} selected',
                          style: TextStyle(fontSize: 12, color: p.foregroundSubtle),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => setModalState(
                            () => selectedIds.addAll(shown.map((t) => t.id)),
                          ),
                          child: Text('select all', style: TextStyle(color: p.accent)),
                        ),
                        TextButton(
                          onPressed: () => setModalState(selectedIds.clear),
                          child: Text('clear', style: TextStyle(color: p.foregroundSubtle)),
                        ),
                      ],
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: shown.length,
                        itemBuilder: (_, idx) {
                          final t = shown[idx];
                          final checked = selectedIds.contains(t.id);
                          return CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            activeColor: p.accent,
                            checkColor: Colors.white,
                            value: checked,
                            title: Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'SegoeUI',
                                fontSize: 15,
                                color: p.foreground,
                              ),
                            ),
                            subtitle: Text(
                              t.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: p.foregroundSubtle),
                            ),
                            onChanged: (v) => setModalState(() {
                              if (v == true) {
                                selectedIds.add(t.id);
                              } else {
                                selectedIds.remove(t.id);
                              }
                            }),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: Text(
                            'cancel',
                            style: TextStyle(color: p.foregroundSubtle),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: selectedIds.isEmpty
                              ? null
                              : () async {
                                  final orderedIds = [
                                    for (final t in tracks)
                                      if (selectedIds.contains(t.id)) t.id,
                                  ];
                                  if (existing == null) {
                                    final pl = await _music.createPlaylist(
                                      nameCtrl.text,
                                      orderedIds,
                                    );
                                    await _music.playPlaylist(pl.id);
                                  } else {
                                    await _music.renamePlaylist(
                                      existing.id,
                                      nameCtrl.text,
                                    );
                                    await _music.updatePlaylistTracks(
                                      existing.id,
                                      orderedIds,
                                    );
                                  }
                                  if (ctx.mounted) Navigator.of(ctx).pop();
                                },
                          style: TextButton.styleFrom(
                            backgroundColor: p.accent,
                            foregroundColor: Colors.white,
                            shape: const RoundedRectangleBorder(),
                          ),
                          child: Text(existing == null ? 'create & play' : 'save'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
  }
}

class _SongListRow extends StatefulWidget {
  final ZuneTrack track;
  final bool isCurrent;
  final bool active;
  final MusicPlayerService music;
  final WP81Palette palette;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  const _SongListRow({
    super.key,
    required this.track,
    required this.isCurrent,
    required this.active,
    required this.music,
    required this.palette,
    required this.onTap,
    required this.onFavorite,
  });

  @override
  State<_SongListRow> createState() => _SongListRowState();
}

class _SongListRowState extends State<_SongListRow> {
  double? _dragSeekMs;

  @override
  void initState() {
    super.initState();
    _maybeFetchThumb();
  }

  @override
  void didUpdateWidget(_SongListRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id) {
      _maybeFetchThumb();
    }
  }

  void _maybeFetchThumb() {
    if (!widget.track.isAsset &&
        !widget.music.libraryCacheReady &&
        widget.music.cachedThumbnail(widget.track.id) == null) {
      widget.music.requestThumbnail(widget.track);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.track;
    final p = widget.palette;
    final isCurrent = widget.isCurrent;
    final durMs = widget.music.duration.inMilliseconds;
    final maxMs = durMs > 0 ? durMs.toDouble() : 1.0;

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: isCurrent
                  ? p.accent.withValues(alpha: 0.14)
                  : p.chrome.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isCurrent
                    ? p.accent.withValues(alpha: 0.85)
                    : p.foreground.withValues(alpha: 0.08),
                width: isCurrent ? 1.2 : 1.0,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    ValueListenableBuilder<int>(
                      valueListenable: widget.music.thumbnailVersion,
                      builder: (_, __, ___) {
                        final provider =
                            widget.music.cachedImageProvider(t.id);
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          clipBehavior: Clip.hardEdge,
                          child: Container(
                            width: 48,
                            height: 48,
                            color: p.accent,
                            alignment: Alignment.center,
                            child: provider != null
                                ? Image(
                                    image: provider,
                                    width: 48,
                                    height: 48,
                                    gaplessPlayback: true,
                                    filterQuality: FilterQuality.low,
                                    fit: BoxFit.cover,
                                  )
                                : const Icon(
                                    Icons.music_note,
                                    size: 24,
                                    color: Colors.white,
                                  ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'SegoeUI',
                              fontSize: 17,
                              fontWeight: isCurrent
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: isCurrent ? p.accent : p.foreground,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${t.artist} • ${t.album}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: p.foregroundSubtle,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      icon: Icon(
                        widget.music.playlists.any(
                          (pl) => pl.trackIds.contains(t.id),
                        )
                            ? Icons.favorite
                            : Icons.favorite_border,
                        size: 20,
                        color: widget.music.playlists.any(
                          (pl) => pl.trackIds.contains(t.id),
                        )
                            ? p.accent
                            : p.foregroundSubtle,
                      ),
                      onPressed: widget.onFavorite,
                    ),
                    if (isCurrent)
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        icon: Icon(
                          widget.active
                              ? Icons.pause_circle_filled
                              : Icons.play_circle_filled,
                          size: 30,
                          color: p.accent,
                        ),
                        onPressed: widget.music.togglePlayPause,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WavySeekBar extends StatefulWidget {
  final double value;
  final bool isPlaying;
  final Color activeColor;
  final Color inactiveColor;
  final bool enabled;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  const _WavySeekBar({
    required this.value,
    required this.isPlaying,
    required this.activeColor,
    required this.inactiveColor,
    required this.enabled,
    required this.onChanged,
    required this.onChangeEnd,
  });

  @override
  State<_WavySeekBar> createState() => _WavySeekBarState();
}

class _WavySeekBarState extends State<_WavySeekBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveCtrl;
  double? _dragValue;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isPlaying) _waveCtrl.repeat();
  }

  @override
  void didUpdateWidget(covariant _WavySeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_waveCtrl.isAnimating) {
      _waveCtrl.repeat();
    } else if (!widget.isPlaying && _waveCtrl.isAnimating) {
      _waveCtrl.stop();
    }
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  double _fractionFor(Offset localPos, double width) {
    if (width <= 0) return 0.0;
    return (localPos.dx / width).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final v = (_dragValue ?? widget.value).clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.enabled
              ? (d) {
                  final f = _fractionFor(d.localPosition, w);
                  widget.onChangeEnd(f);
                }
              : null,
          onHorizontalDragStart: widget.enabled
              ? (d) {
                  final f = _fractionFor(d.localPosition, w);
                  setState(() => _dragValue = f);
                  widget.onChanged(f);
                }
              : null,
          onHorizontalDragUpdate: widget.enabled
              ? (d) {
                  final f = _fractionFor(d.localPosition, w);
                  setState(() => _dragValue = f);
                  widget.onChanged(f);
                }
              : null,
          onHorizontalDragEnd: widget.enabled
              ? (_) {
                  final f = _dragValue ?? widget.value;
                  setState(() => _dragValue = null);
                  widget.onChangeEnd(f);
                }
              : null,
          child: SizedBox(
            height: 22,
            width: double.infinity,
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _waveCtrl,
                builder: (_, __) => CustomPaint(
                  painter: _WavySeekPainter(
                    value: v,
                    phase: _waveCtrl.value * 2 * math.pi,
                    amplitude: widget.isPlaying ? 2.2 : 0.0,
                    activeColor: widget.activeColor,
                    inactiveColor: widget.inactiveColor,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WavySeekPainter extends CustomPainter {
  final double value;
  final double phase;
  final double amplitude;
  final Color activeColor;
  final Color inactiveColor;

  _WavySeekPainter({
    required this.value,
    required this.phase,
    required this.amplitude,
    required this.activeColor,
    required this.inactiveColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final activeX = (size.width * value).clamp(0.0, size.width);

    final inactivePaint = Paint()
      ..color = inactiveColor
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (activeX < size.width) {
      canvas.drawLine(
        Offset(activeX, cy),
        Offset(size.width, cy),
        inactivePaint,
      );
    }

    final activePaint = Paint()
      ..color = activeColor
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (activeX > 0.5) {
      if (amplitude <= 0.05) {
        canvas.drawLine(Offset(0, cy), Offset(activeX, cy), activePaint);
      } else {
        final path = Path();
        const double wavelength = 18.0;
        const double k = (2 * math.pi) / wavelength;
        path.moveTo(0, cy + amplitude * math.sin(phase));
        for (double x = 2.0; x <= activeX; x += 2.0) {
          path.lineTo(x, cy + amplitude * math.sin(x * k - phase));
        }
        path.lineTo(activeX, cy + amplitude * math.sin(activeX * k - phase));
        canvas.drawPath(path, activePaint);
      }
    }

    final thumbPaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(activeX, cy), width: 3.0, height: 12.0),
        const Radius.circular(1.5),
      ),
      thumbPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _WavySeekPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.phase != phase ||
      oldDelegate.amplitude != amplitude ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.inactiveColor != inactiveColor;
}

class _SongGridRow extends StatelessWidget {
  final List<({int index, ZuneTrack track})> entries;
  final int cols;
  final MusicPlayerService music;
  final WP81Palette palette;
  final ValueChanged<({int index, ZuneTrack track})> onTap;

  const _SongGridRow({
    required this.entries,
    required this.cols,
    required this.music,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return RepaintBoundary(
      child: SizedBox(
        height: 144.0,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int i = 0; i < cols; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: i < entries.length
                    ? _buildCell(entries[i], p)
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCell(({int index, ZuneTrack track}) entry, WP81Palette p) {
    final t = entry.track;
    final active = t.id == music.currentTrack?.id && music.isPlaying;
    return GestureDetector(
      onTap: () => onTap(entry),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueListenableBuilder<int>(
            valueListenable: music.thumbnailVersion,
            builder: (_, __, ___) {
              final provider = music.cachedImageProvider(t.id);
              return Container(
                height: 92,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: p.accent,
                  border: active ? Border.all(color: p.foreground, width: 2) : null,
                ),
                alignment: Alignment.center,
                child: provider != null
                    ? Image(
                        image: provider,
                        width: double.infinity,
                        height: 92,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.low,
                        fit: BoxFit.cover,
                      )
                    : const Icon(
                        Icons.music_note,
                        size: 32,
                        color: Colors.white,
                      ),
              );
            },
          ),
          const SizedBox(height: 4),
          Text(
            t.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: active ? p.accent : p.foreground,
            ),
          ),
          Text(
            t.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 11,
              color: p.foregroundSubtle,
            ),
          ),
        ],
      ),
    );
  }
}
