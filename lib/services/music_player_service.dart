import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'platform_bridge.dart';

class ZuneTrack {
  final String id;
  final String title;
  final String artist;
  final String album;
  final String uri;
  final String? albumId;
  final bool isAsset;

  const ZuneTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.uri,
    this.albumId,
    this.isAsset = false,
  });
}

class ZunePlaylist {
  final String id;
  String name;
  String note;
  String? imagePath;
  final List<String> trackIds;

  ZunePlaylist({
    required this.id,
    required this.name,
    this.note = '',
    this.imagePath,
    required this.trackIds,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'note': note,
        if (imagePath != null) 'imagePath': imagePath,
        'trackIds': trackIds,
      };

  factory ZunePlaylist.fromJson(Map<String, dynamic> json) => ZunePlaylist(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Playlist',
        note: json['note']?.toString() ?? '',
        imagePath: json['imagePath']?.toString(),
        trackIds:
            (json['trackIds'] as List?)?.map((e) => e.toString()).toList() ??
                [],
      );
}

/// Persistent background music player shared across ZuneApp, Start tile, and Action Center.
class MusicPlayerService extends ChangeNotifier {
  static const String _keyPlaylistsJson = 'wp81_zune_playlists_json';

  MusicPlayerService._() {
    _configureAudioContext();
    _loadPlaylists();
    _player.onPlayerComplete.listen((_) => next());
    _player.onDurationChanged.listen((d) {
      if (_duration != d) {
        _duration = d;
        notifyListeners();
      }
    });
    _player.onPositionChanged.listen((p) {
      if ((p - _position).abs() >= const Duration(milliseconds: 300) ||
          p == Duration.zero) {
        _position = p;
        positionNotifier.value = p;
      }
    });
  }

  static final MusicPlayerService instance = MusicPlayerService._();

  final AudioPlayer _player = AudioPlayer();

  List<ZuneTrack> _tracks = const [
    ZuneTrack(
      id: 'demo1',
      title: 'Windows Phone Startup',
      artist: 'Microsoft',
      album: 'Lumia 930',
      uri: 'sounds/startup_8.mp3',
      isAsset: true,
    ),
    ZuneTrack(
      id: 'demo2',
      title: 'Alarm Chime 01',
      artist: 'WP8.1',
      album: 'System Sounds',
      uri: 'sounds/alarm01.mp3',
      isAsset: true,
    ),
  ];

  int _currentIndex = 0;
  bool _playing = false;
  bool _hasStarted = false;
  Future<void>? _mediaScan;
  bool _mediaLoaded = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Uint8List? _currentThumbnail;
  String? _thumbnailTrackId;
  final Map<String, Uint8List?> _thumbnailCache = {};
  final Map<String, Uint8List?> _albumThumbnailCache = {};
  final Map<String, ResizeImage> _thumbProviderCache = {};
  final Map<int, int> _thumbFingerprintCounts = {};
  final Set<int> _duplicateThumbFingerprints = {};
  final Set<String> _loadingThumbnails = {};
  final ValueNotifier<int> thumbnailVersion = ValueNotifier<int>(0);
  final ValueNotifier<Duration> positionNotifier =
      ValueNotifier<Duration>(Duration.zero);
  int _activeThumbRequests = 0;
  bool _isInitializingLibrary = false;
  bool _libraryCacheReady = false;
  int _cacheProgress = 0;
  int _cacheTotal = 0;
  List<ZunePlaylist> _playlists = [];
  String? _activePlaylistId;

  List<ZuneTrack> get tracks => _tracks;
  List<ZunePlaylist> get playlists => List.unmodifiable(_playlists);
  String? get activePlaylistId => _activePlaylistId;
  ZunePlaylist? get activePlaylist {
    if (_activePlaylistId == null) return null;
    for (final p in _playlists) {
      if (p.id == _activePlaylistId) return p;
    }
    return null;
  }

  List<ZuneTrack> get queueTracks {
    final pl = activePlaylist;
    if (pl == null) return _tracks;
    final byId = {for (final t in _tracks) t.id: t};
    return [
      for (final id in pl.trackIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  int get currentIndex => _currentIndex;
  bool get isPlaying => _playing;
  bool get isInitializingLibrary => _isInitializingLibrary;
  bool get libraryCacheReady => _libraryCacheReady;
  int get cacheProgress => _cacheProgress;
  int get cacheTotal => _cacheTotal;
  Duration get position => _position;
  Duration get duration => _duration;
  Uint8List? get currentThumbnail => _currentThumbnail;
  ZuneTrack? get currentTrack {
    final q = queueTracks;
    return q.isEmpty ? null : q[_currentIndex % q.length];
  }

  ZuneTrack? get nextTrack {
    final q = queueTracks;
    return q.length > 1 ? q[(_currentIndex + 1) % q.length] : null;
  }

  String? get nowPlayingTitle => _hasStarted ? currentTrack?.title : null;
  String? get nowPlayingArtist => _hasStarted ? currentTrack?.artist : null;
  String? get nextTrackTitle => _hasStarted ? nextTrack?.title : null;
  String? get nextTrackArtist => _hasStarted ? nextTrack?.artist : null;

  static String formatDuration(Duration d) {
    final totalSeconds = d.inSeconds.clamp(0, 359999);
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = hours > 0 ? minutes.toString().padLeft(2, '0') : '$minutes';
    final ss = seconds.toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  }

  Future<void> _configureAudioContext() async {
    try {
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: true,
            contentType: AndroidContentType.music,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gain,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> loadMedia({bool force = false}) {
    if (_mediaLoaded && !force) return Future<void>.value();
    return _mediaScan ??= _scanMedia().whenComplete(() => _mediaScan = null);
  }

  Future<void> _scanMedia() async {
    final media = await PlatformBridge.getMediaAudio();
    if (media == null) return;
    _mediaLoaded = true;
    if (media.isNotEmpty) {
      _tracks = media
          .map((m) => ZuneTrack(
                id: m['id']?.toString() ?? '',
                title: m['title']?.toString() ?? 'Unknown',
                artist: m['artist']?.toString() ?? 'Unknown Artist',
                album: m['album']?.toString() ?? 'Unknown Album',
                uri: m['uri']?.toString() ?? '',
                albumId: m['albumId']?.toString(),
              ))
          .toList();
      if (_currentIndex >= _tracks.length) _currentIndex = 0;
      notifyListeners();
      _refreshThumbnailForCurrentTrack();
    }
  }

  /// Pre-fetches and caches album art for the entire library once on initial open,
  /// deduplicating by albumId so scrolling 200+ songs is completely lag-free.
  Future<void> ensureLibraryCache({bool force = false}) async {
    if (_isInitializingLibrary) return;
    if (_libraryCacheReady && !force) return;

    _isInitializingLibrary = true;
    _cacheProgress = 0;
    _cacheTotal = 0;
    notifyListeners();

    try {
      await loadMedia(force: force);
      if (!_mediaLoaded) return;
      final targets = _tracks.where((t) => !t.isAsset).toList();
      _cacheTotal = targets.length;
      notifyListeners();

      const batchSize = 4;
      for (int i = 0; i < targets.length; i += batchSize) {
        final end =
            (i + batchSize < targets.length) ? i + batchSize : targets.length;
        final batch = targets.sublist(i, end);
        await Future.wait(batch.map(_cacheTrackThumbnail));
        _cacheProgress = end;
        notifyListeners();
      }

      _libraryCacheReady = true;
      thumbnailVersion.value++;
    } finally {
      _isInitializingLibrary = false;
      notifyListeners();
    }
  }

  static int _thumbFingerprint(Uint8List bytes) {
    final len = bytes.length;
    if (len == 0) return 0;
    int h = len;
    final step = (len ~/ 16).clamp(1, len);
    for (int i = 0; i < len; i += step) {
      h = 0x1fffffff & (h * 31 + bytes[i]);
    }
    return h;
  }

  void _recordThumbnail(String trackId, Uint8List? bytes) {
    final valid = (bytes != null && bytes.isNotEmpty) ? bytes : null;
    _thumbnailCache[trackId] = valid;
    if (valid != null) {
      final fp = _thumbFingerprint(valid);
      final count = (_thumbFingerprintCounts[fp] ?? 0) + 1;
      _thumbFingerprintCounts[fp] = count;
      if (count >= 4) {
        _duplicateThumbFingerprints.add(fp);
      }
    }
  }

  bool _isDuplicateThumb(Uint8List bytes) =>
      _duplicateThumbFingerprints.contains(_thumbFingerprint(bytes));

  Future<void> _cacheTrackThumbnail(ZuneTrack track) async {
    if (_thumbnailCache.containsKey(track.id)) return;
    final albumKey = track.albumId;
    if (albumKey != null &&
        albumKey.isNotEmpty &&
        _albumThumbnailCache.containsKey(albumKey)) {
      _recordThumbnail(track.id, _albumThumbnailCache[albumKey]);
      return;
    }
    final bytes = await PlatformBridge.getAudioThumbnail(
      uri: track.uri,
      albumId: track.albumId,
    );
    final result = (bytes != null && bytes.isNotEmpty) ? bytes : null;
    _recordThumbnail(track.id, result);
    if (albumKey != null && albumKey.isNotEmpty) {
      _albumThumbnailCache[albumKey] = result;
    }
  }

  Uint8List? cachedThumbnail(String trackId) {
    final bytes = _thumbnailCache[trackId];
    if (bytes == null || _isDuplicateThumb(bytes)) return null;
    return bytes;
  }

  ImageProvider? cachedImageProvider(String trackId) {
    final bytes = _thumbnailCache[trackId];
    if (bytes == null || bytes.isEmpty || _isDuplicateThumb(bytes)) {
      return null;
    }
    final cached = _thumbProviderCache[trackId];
    if (cached != null) return cached;
    final provider = ResizeImage(
      MemoryImage(bytes),
      width: 120,
      height: 120,
    );
    _thumbProviderCache[trackId] = provider;
    return provider;
  }

  Future<void> requestThumbnail(ZuneTrack track) async {
    if (track.isAsset ||
        _thumbnailCache.containsKey(track.id) ||
        _loadingThumbnails.contains(track.id) ||
        _activeThumbRequests >= 3) {
      return;
    }
    _loadingThumbnails.add(track.id);
    _activeThumbRequests++;
    try {
      final bytes = await PlatformBridge.getAudioThumbnail(
        uri: track.uri,
        albumId: track.albumId,
      );
      _thumbnailCache[track.id] =
          (bytes != null && bytes.isNotEmpty) ? bytes : null;
      if (_thumbnailTrackId == track.id && _thumbnailCache[track.id] != null) {
        _currentThumbnail = _thumbnailCache[track.id];
        notifyListeners();
      }
      thumbnailVersion.value++;
    } finally {
      _loadingThumbnails.remove(track.id);
      _activeThumbRequests = (_activeThumbRequests - 1).clamp(0, 999);
    }
  }

  Future<void> _refreshThumbnailForCurrentTrack() async {
    final t = currentTrack;
    if (t == null || t.isAsset) {
      if (_currentThumbnail != null) {
        _currentThumbnail = null;
        _thumbnailTrackId = null;
        notifyListeners();
      }
      return;
    }
    if (_thumbnailTrackId == t.id) return;
    _thumbnailTrackId = t.id;
    if (_thumbnailCache.containsKey(t.id)) {
      _currentThumbnail = _thumbnailCache[t.id];
      notifyListeners();
      return;
    }
    _currentThumbnail = null;
    notifyListeners();
    final bytes = await PlatformBridge.getAudioThumbnail(
      uri: t.uri,
      albumId: t.albumId,
    );
    _thumbnailCache[t.id] = (bytes != null && bytes.isNotEmpty) ? bytes : null;
    if (_thumbnailTrackId == t.id && _thumbnailCache[t.id] != null) {
      _currentThumbnail = _thumbnailCache[t.id];
      notifyListeners();
    }
  }

  Future<void> playLibraryIndex(int idx) async {
    _activePlaylistId = null;
    await playIndex(idx);
  }

  Future<void> playPlaylist(String playlistId, {int startIndex = 0}) async {
    _activePlaylistId = playlistId;
    if (queueTracks.isEmpty) {
      notifyListeners();
      return;
    }
    await playIndex(startIndex);
  }

  Future<void> playIndex(int idx) async {
    final q = queueTracks;
    if (q.isEmpty) return;
    _currentIndex = idx % q.length;
    final t = q[_currentIndex];
    _refreshThumbnailForCurrentTrack();
    try {
      await _player.stop();
      _position = Duration.zero;
      positionNotifier.value = Duration.zero;
      _duration = Duration.zero;
      if (t.isAsset) {
        await _player.play(AssetSource(t.uri));
      } else {
        await _player.play(DeviceFileSource(t.uri));
      }
      _playing = true;
      _hasStarted = true;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> togglePlayPause() async {
    final q = queueTracks;
    if (q.isEmpty) {
      await loadMedia();
      if (queueTracks.isEmpty) return;
    }
    if (_playing) {
      try {
        await _player.pause();
      } catch (_) {}
      _playing = false;
      notifyListeners();
    } else if (_hasStarted) {
      try {
        await _player.resume();
        _playing = true;
        notifyListeners();
      } catch (_) {
        await playIndex(_currentIndex);
      }
    } else {
      await playIndex(_currentIndex);
    }
  }

  Future<void> next() async {
    final q = queueTracks;
    if (q.isEmpty) return;
    await playIndex((_currentIndex + 1) % q.length);
  }

  Future<void> prev() async {
    final q = queueTracks;
    if (q.isEmpty) return;
    await playIndex((_currentIndex - 1 + q.length) % q.length);
  }

  Future<void> _loadPlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyPlaylistsJson);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List;
        _playlists = list
            .map((e) => ZunePlaylist.fromJson(e as Map<String, dynamic>))
            .toList();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _savePlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _keyPlaylistsJson,
        jsonEncode(_playlists.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<ZunePlaylist> createPlaylist(
    String name,
    List<String> trackIds, {
    String note = '',
    String? imagePath,
  }) async {
    final pl = ZunePlaylist(
      id: 'pl_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim().isEmpty
          ? 'Playlist ${_playlists.length + 1}'
          : name.trim(),
      note: note.trim(),
      imagePath: imagePath,
      trackIds: List<String>.from(trackIds),
    );
    _playlists = [..._playlists, pl];
    await _savePlaylists();
    notifyListeners();
    return pl;
  }

  Future<void> toggleTrackInPlaylist(String playlistId, String trackId) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    final ids = _playlists[idx].trackIds;
    if (ids.contains(trackId)) {
      ids.remove(trackId);
    } else {
      ids.add(trackId);
    }
    if (_activePlaylistId == playlistId &&
        _currentIndex >= queueTracks.length) {
      _currentIndex = queueTracks.isEmpty ? 0 : queueTracks.length - 1;
    }
    await _savePlaylists();
    notifyListeners();
  }

  Future<void> updatePlaylistTracks(
      String playlistId, List<String> trackIds) async {
    for (final pl in _playlists) {
      if (pl.id == playlistId) {
        pl.trackIds
          ..clear()
          ..addAll(trackIds);
        break;
      }
    }
    if (_activePlaylistId == playlistId &&
        _currentIndex >= queueTracks.length) {
      _currentIndex = 0;
    }
    await _savePlaylists();
    notifyListeners();
  }

  Future<void> renamePlaylist(String playlistId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    for (final pl in _playlists) {
      if (pl.id == playlistId) {
        pl.name = trimmed;
        break;
      }
    }
    await _savePlaylists();
    notifyListeners();
  }

  Future<void> deletePlaylist(String playlistId) async {
    _playlists = _playlists.where((p) => p.id != playlistId).toList();
    if (_activePlaylistId == playlistId) {
      _activePlaylistId = null;
      _currentIndex = 0;
    }
    await _savePlaylists();
    notifyListeners();
  }

  Future<void> seek(Duration pos) async {
    final clamped = pos < Duration.zero
        ? Duration.zero
        : (_duration > Duration.zero && pos > _duration ? _duration : pos);
    _position = clamped;
    positionNotifier.value = clamped;
    try {
      await _player.seek(clamped);
    } catch (_) {}
  }
}
