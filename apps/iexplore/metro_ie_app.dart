import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../services/platform_bridge.dart';
import '../../wp81/widgets/metro_controls.dart';
import '../../wp81/wp81_palette.dart';

enum _SearchEngine {
  google('Google', 'G', 'https://www.google.com/search?q='),
  duckduckgo('DuckDuckGo', 'D', 'https://duckduckgo.com/?q='),
  bing('Bing', 'B', 'https://www.bing.com/search?q='),
  brave('Brave', 'Br', 'https://search.brave.com/search?q='),
  yahoo('Yahoo', 'Y', 'https://search.yahoo.com/search?p=');

  final String label;
  final String shortBadge;
  final String queryPrefix;
  const _SearchEngine(this.label, this.shortBadge, this.queryPrefix);

  static _SearchEngine fromName(String? name) {
    for (final e in _SearchEngine.values) {
      if (e.name == name) return e;
    }
    return _SearchEngine.google;
  }
}

class _BrowserTab {
  final String id;
  String url;
  String title;
  int progress;
  bool isLoading;
  WebViewController? controller;

  _BrowserTab({
    required this.id,
    this.url = 'about:home',
    this.title = 'Start',
    this.progress = 0,
    this.isLoading = false,
  });

  bool get isHome => url == 'about:home';
}

class _HistoryEntry {
  final String queryOrUrl;
  final String title;
  final String engine;
  final int timestampMs;

  const _HistoryEntry({
    required this.queryOrUrl,
    required this.title,
    required this.engine,
    required this.timestampMs,
  });

  Map<String, dynamic> toJson() => {
        'q': queryOrUrl,
        't': title,
        'e': engine,
        'ts': timestampMs,
      };

  factory _HistoryEntry.fromJson(Map<String, dynamic> j) => _HistoryEntry(
        queryOrUrl: j['q']?.toString() ?? '',
        title: j['t']?.toString() ?? '',
        engine: j['e']?.toString() ?? 'google',
        timestampMs: (j['ts'] as num?)?.toInt() ?? 0,
      );
}

enum _DownloadStatus { downloading, paused, completed, failed }

class _ChunkRange {
  final int index;
  final int start;
  final int end;
  int downloaded;

  _ChunkRange({
    required this.index,
    required this.start,
    required this.end,
    this.downloaded = 0,
  });

  int get currentOffset => start + downloaded;
  int get length => end - start + 1;
  bool get isDone => downloaded >= length;
}

class _DownloadTask {
  final String id;
  final String url;
  final String fileName;
  final String savePath;
  int totalBytes;
  int downloadedBytes;
  double speedBytesPerSec;
  bool supportsRanges;
  int chunkCount;
  _DownloadStatus status;
  String? errorMessage;
  List<_ChunkRange> chunks;
  int cancelToken;

  _DownloadTask({
    required this.id,
    required this.url,
    required this.fileName,
    required this.savePath,
    this.totalBytes = 0,
    this.downloadedBytes = 0,
    this.speedBytesPerSec = 0,
    this.supportsRanges = false,
    this.chunkCount = 1,
    this.status = _DownloadStatus.downloading,
    this.errorMessage,
    this.chunks = const [],
    this.cancelToken = 0,
  });

  double get progress =>
      totalBytes > 0 ? (downloadedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;
}

enum _IEOverlay { none, tabs, history, downloads, settings }

/// Modern Windows Mobile Internet Explorer with live progress bar, floating bottom
/// search bar, multi-chunk resumable download manager, search history, tabs, and
/// Google-default / permanent search engine selection.
class MetroIEApp extends StatefulWidget {
  final WP81Palette palette;
  final String? initialUrl;

  const MetroIEApp({super.key, required this.palette, this.initialUrl});

  @override
  State<MetroIEApp> createState() => _MetroIEAppState();
}

class _MetroIEAppState extends State<MetroIEApp> implements MetroBackHandler {
  static const String _keyDefaultEngine = 'wp81_ie_default_engine';
  static const String _keyHistoryJson = 'wp81_ie_history_json';

  static const Set<String> _downloadExtensions = {
    'apk', 'aab', 'xapk', 'zip', 'tar', 'gz', 'tgz', 'rar', '7z', 'bz2',
    'xz', 'iso', 'img', 'exe', 'msi', 'deb', 'rpm', 'pdf', 'mp3', 'flac',
    'wav', 'mp4', 'mkv', 'avi', 'mov', 'webm', 'bin', 'dmg', 'docx', 'xlsx',
  };

  final TextEditingController _barCtrl = TextEditingController();
  final TextEditingController _homeSearchCtrl = TextEditingController();
  final List<_BrowserTab> _tabs = [];
  final List<_HistoryEntry> _history = [];
  final List<_DownloadTask> _downloads = [];

  int _activeTabIdx = 0;
  _IEOverlay _overlay = _IEOverlay.none;
  _SearchEngine _permanentEngine = _SearchEngine.google;
  _SearchEngine _sessionEngine = _SearchEngine.google;
  bool _makeSelectionPermanent = true;
  bool _desktopMode = false;

  bool get _supportsWebView =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  _BrowserTab get _tab => _tabs[_activeTabIdx];

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    final startUrl =
        (widget.initialUrl != null && widget.initialUrl!.isNotEmpty)
            ? widget.initialUrl!
            : 'about:home';
    final first = _BrowserTab(
      id: 'tab_${DateTime.now().millisecondsSinceEpoch}',
      url: startUrl,
      title: startUrl == 'about:home' ? 'Start' : startUrl,
    );
    _tabs.add(first);
    _syncBarText();
    if (!first.isHome && _supportsWebView) {
      _attachWebView(first);
      first.controller?.loadRequest(Uri.parse(startUrl));
    }
  }

  @override
  void dispose() {
    for (final d in _downloads) {
      d.cancelToken++;
    }
    _barCtrl.dispose();
    _homeSearchCtrl.dispose();
    super.dispose();
  }

  @override
  bool handleBack() {
    if (_overlay != _IEOverlay.none) {
      setState(() => _overlay = _IEOverlay.none);
      return true;
    }
    final tab = _tab;
    if (!tab.isHome) {
      final ctrl = tab.controller;
      if (ctrl == null) {
        _goHome(tab);
        return true;
      }
      ctrl.canGoBack().then((canBack) {
        if (!mounted) return;
        if (canBack) {
          ctrl.goBack();
        } else {
          _goHome(tab);
        }
      });
      return true;
    }
    return false;
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final engName = prefs.getString(_keyDefaultEngine);
      final eng = _SearchEngine.fromName(engName);
      final rawHist = prefs.getString(_keyHistoryJson);
      final loadedHist = <_HistoryEntry>[];
      if (rawHist != null && rawHist.isNotEmpty) {
        final list = jsonDecode(rawHist) as List;
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            loadedHist.add(_HistoryEntry.fromJson(item));
          } else if (item is Map) {
            loadedHist.add(
              _HistoryEntry.fromJson(Map<String, dynamic>.from(item)),
            );
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _permanentEngine = eng;
        _sessionEngine = eng;
        _history
          ..clear()
          ..addAll(loadedHist);
      });
    } catch (_) {}
  }

  Future<void> _saveDefaultEngine(_SearchEngine eng) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyDefaultEngine, eng.name);
    } catch (_) {}
  }

  Future<void> _saveHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _keyHistoryJson,
        jsonEncode(_history.take(80).map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  void _recordHistory(String queryOrUrl, String title, _SearchEngine eng) {
    if (queryOrUrl.isEmpty || queryOrUrl == 'about:home') return;
    _history.removeWhere((h) => h.queryOrUrl == queryOrUrl);
    _history.insert(
      0,
      _HistoryEntry(
        queryOrUrl: queryOrUrl,
        title: title.isEmpty ? queryOrUrl : title,
        engine: eng.label,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    if (_history.length > 80) {
      _history.removeRange(80, _history.length);
    }
    _saveHistory();
  }

  void _syncBarText() {
    _barCtrl.text = _tab.isHome ? '' : _tab.url;
  }

  void _goHome(_BrowserTab tab) {
    setState(() {
      tab.url = 'about:home';
      tab.title = 'Start';
      tab.progress = 0;
      tab.isLoading = false;
      _overlay = _IEOverlay.none;
      _syncBarText();
    });
  }

  void _attachWebView(_BrowserTab tab) {
    if (!_supportsWebView || tab.controller != null) return;
    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(
        _desktopMode
            ? 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36'
            : null,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (!mounted) return;
            setState(() {
              tab.progress = p.clamp(0, 100);
              tab.isLoading = p < 100;
            });
          },
          onPageStarted: (url) {
            if (!mounted) return;
            setState(() {
              tab.url = url;
              tab.isLoading = true;
              tab.progress = 10;
              if (_tab.id == tab.id) _syncBarText();
            });
          },
          onPageFinished: (url) async {
            String title = url;
            try {
              final t = await tab.controller?.getTitle();
              if (t != null && t.trim().isNotEmpty) title = t.trim();
            } catch (_) {}
            if (!mounted) return;
            setState(() {
              tab.url = url;
              tab.title = title;
              tab.isLoading = false;
              tab.progress = 100;
              if (_tab.id == tab.id) _syncBarText();
            });
            _recordHistory(url, title, _sessionEngine);
          },
          onNavigationRequest: (req) {
            final uri = Uri.tryParse(req.url);
            if (uri != null && _looksDownloadable(uri)) {
              _enqueueDownload(req.url);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    tab.controller = ctrl;
  }

  bool _looksDownloadable(Uri uri) {
    final seg = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';
    final dot = seg.lastIndexOf('.');
    if (dot < 0) return false;
    final ext = seg.substring(dot + 1).toLowerCase();
    return _downloadExtensions.contains(ext);
  }

  void _selectEngine(_SearchEngine eng, {bool? forcePermanent}) {
    final perm = forcePermanent ?? _makeSelectionPermanent;
    setState(() {
      _sessionEngine = eng;
      if (perm) {
        _permanentEngine = eng;
      }
    });
    if (perm) {
      _saveDefaultEngine(eng);
    }
  }

  void _navigateInput(String rawInput, {_SearchEngine? overrideEngine}) {
    final input = rawInput.trim();
    if (input.isEmpty) return;

    final engine = overrideEngine ?? _sessionEngine;
    if (_makeSelectionPermanent && _permanentEngine != engine) {
      _permanentEngine = engine;
      _saveDefaultEngine(engine);
    }

    String targetUrl;
    if (input.startsWith('http://') || input.startsWith('https://')) {
      targetUrl = input;
      _recordHistory(targetUrl, targetUrl, engine);
    } else if (input.contains('.') &&
        !input.contains(' ') &&
        !input.startsWith('.')) {
      targetUrl = 'https://$input';
      _recordHistory(targetUrl, targetUrl, engine);
    } else {
      targetUrl = '${engine.queryPrefix}${Uri.encodeComponent(input)}';
      _recordHistory(input, '$input (${engine.label})', engine);
    }

    final tab = _tab;
    setState(() {
      tab.url = targetUrl;
      tab.title = input;
      tab.isLoading = true;
      tab.progress = 5;
      _overlay = _IEOverlay.none;
      _syncBarText();
    });

    if (_supportsWebView) {
      _attachWebView(tab);
      tab.controller?.loadRequest(Uri.parse(targetUrl));
    }

    // If user unchecked "permanent", revert next search to saved permanent default
    if (!_makeSelectionPermanent) {
      _sessionEngine = _permanentEngine;
    }
  }

  // ---------------------------------------------------------------------------
  // Multi-chunk Resumable Download Manager
  // ---------------------------------------------------------------------------

  Future<String> _resolveDownloadPath(String fileName) async {
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    try {
      final androidDl = Directory('/storage/emulated/0/Download');
      if (await androidDl.exists()) {
        return '${androidDl.path}/$safeName';
      }
    } catch (_) {}
    final docs = await getApplicationDocumentsDirectory();
    return '${docs.path}/$safeName';
  }

  Future<void> _enqueueDownload(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    final rawName = uri.pathSegments.isNotEmpty &&
            uri.pathSegments.last.trim().isNotEmpty
        ? Uri.decodeComponent(uri.pathSegments.last.trim())
        : 'download_${DateTime.now().millisecondsSinceEpoch}.bin';
    final savePath = await _resolveDownloadPath(rawName);
    final task = _DownloadTask(
      id: 'dl_${DateTime.now().microsecondsSinceEpoch}',
      url: rawUrl,
      fileName: rawName,
      savePath: savePath,
      status: _DownloadStatus.downloading,
    );
    setState(() {
      _downloads.insert(0, task);
      _overlay = _IEOverlay.downloads;
    });
    _startOrResumeDownload(task);
  }

  Future<void> _startOrResumeDownload(_DownloadTask task) async {
    final token = ++task.cancelToken;
    setState(() {
      task.status = _DownloadStatus.downloading;
      task.errorMessage = null;
    });

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..idleTimeout = const Duration(seconds: 20);

    try {
      // Probe file size and range support if not yet known.
      if (task.totalBytes <= 0 || task.chunks.isEmpty) {
        int contentLength = -1;
        bool acceptRanges = false;
        try {
          final headReq = await client.headUrl(Uri.parse(task.url));
          final headRes = await headReq.close();
          contentLength = headRes.contentLength;
          final ar = headRes.headers.value(HttpHeaders.acceptRangesHeader) ?? '';
          acceptRanges = ar.toLowerCase().contains('bytes') && contentLength > 0;
          await headRes.drain<void>();
        } catch (_) {}

        task.totalBytes = contentLength > 0 ? contentLength : 0;
        task.supportsRanges = acceptRanges;

        if (acceptRanges && task.totalBytes > 512 * 1024) {
          const int workers = 4;
          task.chunkCount = workers;
          final chunkSize = (task.totalBytes / workers).ceil();
          final ranges = <_ChunkRange>[];
          for (int i = 0; i < workers; i++) {
            final start = i * chunkSize;
            if (start >= task.totalBytes) break;
            final end = ((i + 1) * chunkSize - 1).clamp(0, task.totalBytes - 1);
            ranges.add(_ChunkRange(index: i, start: start, end: end));
          }
          task.chunks = ranges;
          task.chunkCount = ranges.length;
        } else {
          task.chunkCount = 1;
          task.chunks = [
            _ChunkRange(
              index: 0,
              start: 0,
              end: task.totalBytes > 0 ? task.totalBytes - 1 : -1,
              downloaded: task.downloadedBytes,
            ),
          ];
        }
      }

      if (task.chunks.length > 1) {
        // Multi-chunk concurrent download writing to .part files for stability.
        final sw = Stopwatch()..start();
        int bytesAtLastTick = task.downloadedBytes;
        int lastUiMs = 0;

        void reportProgress() {
          if (!mounted || task.cancelToken != token) return;
          final now = sw.elapsedMilliseconds;
          if (now - lastUiMs < 120) return;
          final dt = (now - lastUiMs) / 1000.0;
          lastUiMs = now;
          final totalDone =
              task.chunks.fold<int>(0, (sum, c) => sum + c.downloaded);
          final delta = (totalDone - bytesAtLastTick).clamp(0, 1 << 30);
          bytesAtLastTick = totalDone;
          setState(() {
            task.downloadedBytes = totalDone;
            if (dt > 0) task.speedBytesPerSec = delta / dt;
          });
        }

        Future<void> runChunk(_ChunkRange chunk) async {
          if (chunk.isDone) return;
          final partFile = File('${task.savePath}.part${chunk.index}');
          if (await partFile.exists()) {
            chunk.downloaded = (await partFile.length()).clamp(0, chunk.length);
          } else {
            await partFile.parent.create(recursive: true);
          }
          if (chunk.isDone) return;

          int retries = 0;
          while (!chunk.isDone && task.cancelToken == token) {
            IOSink? sink;
            try {
              final req = await client.getUrl(Uri.parse(task.url));
              req.headers.set(
                HttpHeaders.rangeHeader,
                'bytes=${chunk.currentOffset}-${chunk.end}',
              );
              final res = await req.close();
              if (res.statusCode != 200 && res.statusCode != 206) {
                throw HttpException('HTTP ${res.statusCode}');
              }
              sink = partFile.openWrite(mode: FileMode.append);
              await for (final data in res) {
                if (task.cancelToken != token) {
                  await sink.flush();
                  await sink.close();
                  return;
                }
                sink.add(data);
                chunk.downloaded += data.length;
                reportProgress();
              }
              await sink.flush();
              await sink.close();
              sink = null;
            } catch (e) {
              try {
                await sink?.flush();
                await sink?.close();
              } catch (_) {}
              if (task.cancelToken != token) return;
              retries++;
              if (retries > 5) rethrow;
              await Future.delayed(Duration(milliseconds: 500 * retries));
            }
          }
        }

        await Future.wait(task.chunks.map(runChunk));
        if (task.cancelToken != token) return;

        // Assemble .part files into final file.
        final outFile = File(task.savePath);
        await outFile.parent.create(recursive: true);
        final outSink = outFile.openWrite();
        for (final c in task.chunks) {
          final pf = File('${task.savePath}.part${c.index}');
          if (await pf.exists()) {
            await outSink.addStream(pf.openRead());
            await pf.delete();
          }
        }
        await outSink.flush();
        await outSink.close();
      } else {
        // Single-stream resumable download (uses Range if supported).
        final chunk = task.chunks.first;
        final outFile = File(task.savePath);
        await outFile.parent.create(recursive: true);
        if (task.supportsRanges && await outFile.exists()) {
          chunk.downloaded = await outFile.length();
          task.downloadedBytes = chunk.downloaded;
        } else {
          chunk.downloaded = 0;
          task.downloadedBytes = 0;
          if (await outFile.exists()) await outFile.delete();
        }

        int retries = 0;
        final sw = Stopwatch()..start();
        int bytesAtLastTick = task.downloadedBytes;
        int lastUiMs = 0;

        while (task.cancelToken == token) {
          IOSink? sink;
          try {
            final req = await client.getUrl(Uri.parse(task.url));
            if (task.supportsRanges && chunk.downloaded > 0) {
              req.headers.set(
                HttpHeaders.rangeHeader,
                'bytes=${chunk.downloaded}-',
              );
            }
            final res = await req.close();
            if (task.totalBytes <= 0 && res.contentLength > 0) {
              task.totalBytes = res.contentLength + chunk.downloaded;
            }
            final appendMode = res.statusCode == 206;
            if (!appendMode && chunk.downloaded > 0) {
              chunk.downloaded = 0;
              task.downloadedBytes = 0;
            }
            sink = outFile.openWrite(
              mode: appendMode ? FileMode.append : FileMode.write,
            );
            await for (final data in res) {
              if (task.cancelToken != token) {
                await sink.flush();
                await sink.close();
                return;
              }
              sink.add(data);
              chunk.downloaded += data.length;
              task.downloadedBytes = chunk.downloaded;
              final now = sw.elapsedMilliseconds;
              if (mounted && now - lastUiMs >= 120) {
                final dt = (now - lastUiMs) / 1000.0;
                lastUiMs = now;
                final delta =
                    (task.downloadedBytes - bytesAtLastTick).clamp(0, 1 << 30);
                bytesAtLastTick = task.downloadedBytes;
                setState(() {
                  if (dt > 0) task.speedBytesPerSec = delta / dt;
                });
              }
            }
            await sink.flush();
            await sink.close();
            break;
          } catch (e) {
            try {
              await sink?.flush();
              await sink?.close();
            } catch (_) {}
            if (task.cancelToken != token) return;
            retries++;
            if (retries > 5 || !task.supportsRanges) rethrow;
            await Future.delayed(Duration(milliseconds: 500 * retries));
          }
        }
      }

      if (mounted && task.cancelToken == token) {
        setState(() {
          task.downloadedBytes =
              task.totalBytes > 0 ? task.totalBytes : task.downloadedBytes;
          if (task.totalBytes <= 0) task.totalBytes = task.downloadedBytes;
          task.speedBytesPerSec = 0;
          task.status = _DownloadStatus.completed;
        });
      }
    } catch (e) {
      if (mounted && task.cancelToken == token) {
        setState(() {
          task.speedBytesPerSec = 0;
          task.status = _DownloadStatus.failed;
          task.errorMessage = e.toString();
        });
      }
    } finally {
      client.close(force: false);
    }
  }

  void _pauseDownload(_DownloadTask task) {
    task.cancelToken++;
    setState(() {
      task.speedBytesPerSec = 0;
      task.status = _DownloadStatus.paused;
    });
  }

  void _cancelDownload(_DownloadTask task) {
    task.cancelToken++;
    setState(() => _downloads.removeWhere((d) => d.id == task.id));
    try {
      final f = File(task.savePath);
      if (f.existsSync()) f.deleteSync();
      for (final c in task.chunks) {
        final pf = File('${task.savePath}.part${c.index}');
        if (pf.existsSync()) pf.deleteSync();
      }
    } catch (_) {}
  }

  static String _fmtBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final p = WP81PaletteScope.maybeOf(context) ?? widget.palette;
    final navBottom = MediaQuery.viewPaddingOf(context).bottom;
    final bottomOffset = navBottom > 28 ? navBottom + 10.0 : 12.0;

    return Container(
      color: p.background,
      child: Stack(
        children: [
          Positioned.fill(
            bottom: _overlay == _IEOverlay.none ? bottomOffset + 70 : 0,
            child: switch (_overlay) {
              _IEOverlay.tabs => _buildTabsOverlay(p),
              _IEOverlay.history => _buildHistoryOverlay(p),
              _IEOverlay.downloads => _buildDownloadsOverlay(p),
              _IEOverlay.settings => _buildSettingsOverlay(p),
              _IEOverlay.none => _tab.isHome
                  ? _buildHomeStartPage(p)
                  : (_supportsWebView && _tab.controller != null
                      ? WebViewWidget(
                          key: ValueKey(_tab.id),
                          controller: _tab.controller!,
                        )
                      : _buildFallbackBrowserView(p)),
            },
          ),
          // Live progress bar at top edge when loading a website
          if (_overlay == _IEOverlay.none && _tab.isLoading)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: LinearProgressIndicator(
                value: _tab.progress > 0 ? _tab.progress / 100.0 : null,
                backgroundColor: p.chrome.withValues(alpha: 0.4),
                color: p.accent,
                minHeight: 3,
              ),
            ),
          // Floating bottom search/address bar (Windows Mobile IE layout)
          if (_overlay == _IEOverlay.none)
            Positioned(
              left: 14,
              right: 14,
              bottom: bottomOffset,
              child: _buildFloatingBottomBar(p),
            ),
        ],
      ),
    );
  }

  Widget _buildHomeStartPage(WP81Palette p) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 48, 22, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'INTERNET EXPLORER',
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                color: p.accent,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'hi, winx user',
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 38,
                fontWeight: FontWeight.w300,
                height: 1.08,
                color: p.foreground,
              ),
            ),
            const SizedBox(height: 26),
            // Search input box
            Container(
              height: 48,
              decoration: BoxDecoration(
                color: p.chrome,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.accent.withValues(alpha: 0.55)),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Icon(Icons.search_rounded, color: p.accent, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _homeSearchCtrl,
                      style: TextStyle(
                        color: p.foreground,
                        fontFamily: 'SegoeUI',
                        fontSize: 15,
                      ),
                      cursorColor: p.accent,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: 'search with ${_sessionEngine.label} or URL',
                        hintStyle: TextStyle(
                          color: p.foregroundSubtle,
                          fontFamily: 'SegoeUI',
                          fontSize: 14,
                        ),
                      ),
                      onSubmitted: (v) {
                        _homeSearchCtrl.clear();
                        _navigateInput(v);
                      },
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.arrow_forward_rounded, color: p.accent),
                    onPressed: () {
                      final q = _homeSearchCtrl.text;
                      _homeSearchCtrl.clear();
                      _navigateInput(q);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Engine selector pills (choose/force engine before searching)
            Text(
              'search engine',
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 12.5,
                color: p.foregroundSubtle,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final eng in _SearchEngine.values)
                  GestureDetector(
                    onTap: () => _selectEngine(eng),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: _sessionEngine == eng ? p.accent : p.chrome,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _sessionEngine == eng
                              ? p.accent
                              : p.foreground.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Text(
                        eng.label,
                        style: TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 13,
                          fontWeight: _sessionEngine == eng
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: _sessionEngine == eng
                              ? Colors.white
                              : p.foreground,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                SizedBox(
                  height: 28,
                  width: 28,
                  child: Checkbox(
                    value: _makeSelectionPermanent,
                    activeColor: p.accent,
                    onChanged: (val) {
                      final perm = val ?? true;
                      setState(() {
                        _makeSelectionPermanent = perm;
                        if (perm) _permanentEngine = _sessionEngine;
                      });
                      if (perm) _saveDefaultEngine(_sessionEngine);
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      final next = !_makeSelectionPermanent;
                      setState(() {
                        _makeSelectionPermanent = next;
                        if (next) _permanentEngine = _sessionEngine;
                      });
                      if (next) _saveDefaultEngine(_sessionEngine);
                    },
                    child: Text(
                      'Always use ${_sessionEngine.label} permanently',
                      style: TextStyle(
                        fontFamily: 'SegoeUI',
                        fontSize: 13,
                        color: p.foregroundSubtle,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingBottomBar(WP81Palette p) {
    final activeDownloads = _downloads
        .where((d) => d.status == _DownloadStatus.downloading)
        .length;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
      decoration: BoxDecoration(
        color: p.chrome,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _tab.isLoading
              ? p.accent.withValues(alpha: 0.7)
              : p.foreground.withValues(alpha: 0.12),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.34),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_tab.isLoading)
            Padding(
              padding: const EdgeInsets.only(bottom: 5, left: 6, right: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: _tab.progress > 0 ? _tab.progress / 100.0 : null,
                  backgroundColor: p.foreground.withValues(alpha: 0.12),
                  color: p.accent,
                  minHeight: 2.5,
                ),
              ),
            ),
          Row(
            children: [
              if (!_tab.isHome)
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 30, minHeight: 34),
                  icon: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: p.foreground,
                  ),
                  onPressed: handleBack,
                ),
              // Quick Search Engine switch button
              PopupMenuButton<_SearchEngine>(
                padding: EdgeInsets.zero,
                tooltip: 'Search engine (${_sessionEngine.label})',
                color: p.chrome,
                onSelected: (eng) => _selectEngine(eng),
                itemBuilder: (_) => [
                  for (final eng in _SearchEngine.values)
                    PopupMenuItem(
                      value: eng,
                      child: Row(
                        children: [
                          Icon(
                            _sessionEngine == eng
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            size: 16,
                            color: p.accent,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            eng.label,
                            style: TextStyle(color: p.onChrome),
                          ),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _sessionEngine.shortBadge,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: p.accent,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _barCtrl,
                  style: TextStyle(
                    color: p.foreground,
                    fontFamily: 'SegoeUI',
                    fontSize: 14,
                  ),
                  cursorColor: p.accent,
                  textInputAction: TextInputAction.go,
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    hintText: 'search (${_sessionEngine.label}) or enter url',
                    hintStyle: TextStyle(
                      color: p.foregroundSubtle,
                      fontFamily: 'SegoeUI',
                      fontSize: 13.5,
                    ),
                  ),
                  onSubmitted: _navigateInput,
                ),
              ),
              if (!_tab.isHome)
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                  icon: Icon(
                    _tab.isLoading
                        ? Icons.close_rounded
                        : Icons.refresh_rounded,
                    size: 20,
                    color: p.foreground,
                  ),
                  onPressed: () {
                    if (_tab.isLoading) {
                      _tab.controller?.runJavaScript('window.stop();');
                      setState(() => _tab.isLoading = false);
                    } else {
                      _tab.controller?.reload();
                    }
                  },
                ),
              // Tabs counter button
              GestureDetector(
                onTap: () => setState(() => _overlay = _IEOverlay.tabs),
                child: Container(
                  width: 26,
                  height: 26,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: p.foreground, width: 1.6),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${_tabs.length}',
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.foreground,
                    ),
                  ),
                ),
              ),
              // Browser menu (Downloads, History, Home, Engine Settings)
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                icon: Icon(
                  activeDownloads > 0
                      ? Icons.downloading_rounded
                      : Icons.more_horiz_rounded,
                  color: activeDownloads > 0 ? p.accent : p.foreground,
                ),
                color: p.chrome,
                onSelected: (action) {
                  if (action == 'home') {
                    _goHome(_tab);
                  } else if (action == 'downloads') {
                    setState(() => _overlay = _IEOverlay.downloads);
                  } else if (action == 'history') {
                    setState(() => _overlay = _IEOverlay.history);
                  } else if (action == 'settings') {
                    setState(() => _overlay = _IEOverlay.settings);
                  } else if (action == 'download_url' && !_tab.isHome) {
                    _enqueueDownload(_tab.url);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'home',
                    child: Text('Start page', style: TextStyle(color: p.onChrome)),
                  ),
                  PopupMenuItem(
                    value: 'downloads',
                    child: Text(
                      'Downloads (${_downloads.length})',
                      style: TextStyle(color: p.onChrome),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'history',
                    child: Text(
                      'Search history (${_history.length})',
                      style: TextStyle(color: p.onChrome),
                    ),
                  ),
                  if (!_tab.isHome)
                    PopupMenuItem(
                      value: 'download_url',
                      child: Text(
                        'Download current URL',
                        style: TextStyle(color: p.onChrome),
                      ),
                    ),
                  PopupMenuItem(
                    value: 'settings',
                    child: Text(
                      'Browser settings',
                      style: TextStyle(color: p.onChrome),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOverlayHeader(String title, WP81Palette p, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 14, 10),
      child: Row(
        children: [
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            icon: Icon(Icons.arrow_back_rounded, color: p.accent, size: 24),
            onPressed: () => setState(() => _overlay = _IEOverlay.none),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 30,
                fontWeight: FontWeight.w300,
                color: p.foreground,
              ),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _buildTabsOverlay(WP81Palette p) {
    return Column(
      children: [
        _buildOverlayHeader(
          'tabs',
          p,
          trailing: TextButton.icon(
            onPressed: () {
              final tab = _BrowserTab(
                id: 'tab_${DateTime.now().millisecondsSinceEpoch}',
              );
              setState(() {
                _tabs.add(tab);
                _activeTabIdx = _tabs.length - 1;
                _overlay = _IEOverlay.none;
                _syncBarText();
              });
            },
            icon: Icon(Icons.add, color: p.accent),
            label: Text('new tab', style: TextStyle(color: p.accent)),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: _tabs.length,
            itemBuilder: (_, idx) {
              final t = _tabs[idx];
              final active = idx == _activeTabIdx;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: active ? p.accent.withValues(alpha: 0.16) : p.chrome,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: active
                        ? p.accent
                        : p.foreground.withValues(alpha: 0.10),
                  ),
                ),
                child: ListTile(
                  onTap: () {
                    setState(() {
                      _activeTabIdx = idx;
                      _overlay = _IEOverlay.none;
                      _syncBarText();
                    });
                  },
                  title: Text(
                    t.isHome ? 'hi, winx user (Start)' : t.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                      color: active ? p.accent : p.foreground,
                    ),
                  ),
                  subtitle: Text(
                    t.url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: p.foregroundSubtle,
                    ),
                  ),
                  trailing: _tabs.length > 1
                      ? IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            color: p.foregroundSubtle,
                          ),
                          onPressed: () {
                            setState(() {
                              _tabs.removeAt(idx);
                              if (_activeTabIdx >= _tabs.length) {
                                _activeTabIdx = _tabs.length - 1;
                              }
                              _syncBarText();
                            });
                          },
                        )
                      : null,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryOverlay(WP81Palette p) {
    return Column(
      children: [
        _buildOverlayHeader(
          'history',
          p,
          trailing: _history.isNotEmpty
              ? TextButton(
                  onPressed: () {
                    setState(_history.clear);
                    _saveHistory();
                  },
                  child: Text('clear all', style: TextStyle(color: p.accent)),
                )
              : null,
        ),
        Expanded(
          child: _history.isEmpty
              ? Center(
                  child: Text(
                    'no search history yet',
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 16,
                      color: p.foregroundSubtle,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  itemCount: _history.length,
                  itemBuilder: (_, idx) {
                    final h = _history[idx];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.history_rounded, color: p.accent),
                      title: Text(
                        h.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.foreground),
                      ),
                      subtitle: Text(
                        '${h.queryOrUrl} • ${h.engine}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: p.foregroundSubtle,
                        ),
                      ),
                      onTap: () => _navigateInput(h.queryOrUrl),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildDownloadsOverlay(WP81Palette p) {
    return Column(
      children: [
        _buildOverlayHeader('downloads', p),
        Expanded(
          child: _downloads.isEmpty
              ? Center(
                  child: Text(
                    'no downloads yet\ntap downloadable links or Download current URL',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 15,
                      color: p.foregroundSubtle,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  itemCount: _downloads.length,
                  itemBuilder: (_, idx) {
                    final d = _downloads[idx];
                    final pct = (d.progress * 100).round();
                    final speedText = d.speedBytesPerSec > 0
                        ? '${_fmtBytes(d.speedBytesPerSec.round())}/s'
                        : '';
                    final sizeText = d.totalBytes > 0
                        ? '${_fmtBytes(d.downloadedBytes)} / ${_fmtBytes(d.totalBytes)}'
                        : _fmtBytes(d.downloadedBytes);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.chrome,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: d.status == _DownloadStatus.completed
                              ? p.accent
                              : p.foreground.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  d.fileName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'SegoeUI',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: p.foreground,
                                  ),
                                ),
                              ),
                              if (d.chunkCount > 1)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.accent.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${d.chunkCount}x chunks',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: p.accent,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: d.totalBytes > 0 ? d.progress : null,
                              backgroundColor:
                                  p.foreground.withValues(alpha: 0.14),
                              color: p.accent,
                              minHeight: 5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  switch (d.status) {
                                    _DownloadStatus.downloading =>
                                      '$pct% • $sizeText ${speedText.isNotEmpty ? "• $speedText" : ""}',
                                    _DownloadStatus.paused =>
                                      'Paused ($pct%) • $sizeText',
                                    _DownloadStatus.completed =>
                                      'Completed • $sizeText',
                                    _DownloadStatus.failed =>
                                      'Failed • ${d.errorMessage ?? "Network error"}',
                                  },
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.foregroundSubtle,
                                  ),
                                ),
                              ),
                              if (d.status == _DownloadStatus.downloading)
                                IconButton(
                                  icon: Icon(
                                    Icons.pause_rounded,
                                    color: p.accent,
                                  ),
                                  onPressed: () => _pauseDownload(d),
                                )
                              else if (d.status == _DownloadStatus.paused ||
                                  d.status == _DownloadStatus.failed)
                                IconButton(
                                  icon: Icon(
                                    Icons.play_arrow_rounded,
                                    color: p.accent,
                                  ),
                                  onPressed: () => _startOrResumeDownload(d),
                                )
                              else if (d.status == _DownloadStatus.completed)
                                TextButton(
                                  onPressed: () =>
                                      PlatformBridge.openFile(d.savePath),
                                  child: Text(
                                    'open',
                                    style: TextStyle(color: p.accent),
                                  ),
                                ),
                              IconButton(
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: p.foregroundSubtle,
                                  size: 20,
                                ),
                                onPressed: () => _cancelDownload(d),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSettingsOverlay(WP81Palette p) {
    return Column(
      children: [
        _buildOverlayHeader('settings', p),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            children: [
              Text(
                'permanent default search engine',
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 18,
                  color: p.foreground,
                ),
              ),
              const SizedBox(height: 8),
              for (final eng in _SearchEngine.values)
                RadioListTile<_SearchEngine>(
                  value: eng,
                  groupValue: _permanentEngine,
                  activeColor: p.accent,
                  contentPadding: EdgeInsets.zero,
                  title: Text(eng.label, style: TextStyle(color: p.foreground)),
                  onChanged: (v) {
                    if (v != null) _selectEngine(v, forcePermanent: true);
                  },
                ),
              const Divider(height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: p.accent,
                title: Text(
                  'Desktop website mode',
                  style: TextStyle(color: p.foreground),
                ),
                value: _desktopMode,
                onChanged: (v) => setState(() => _desktopMode = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFallbackBrowserView(WP81Palette p) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.public, size: 54, color: p.accent),
            const SizedBox(height: 12),
            Text(
              _tab.url,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.foreground, fontSize: 16),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: () => launchUrl(Uri.parse(_tab.url)),
              child: const Text('open in system browser'),
            ),
          ],
        ),
      ),
    );
  }
}
