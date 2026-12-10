import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import '../../services/platform_bridge.dart';
import '../../wp81/widgets/metro_controls.dart';
import '../../wp81/wp81_palette.dart';

/// WP8.1 Files app with Internal Storage, microSD, USB OTG, select mode,
/// copy/cut/paste clipboard, and PhotoViewer.
class MetroFilesApp extends StatefulWidget {
  final WP81Palette palette;
  const MetroFilesApp({super.key, required this.palette});

  @override
  State<MetroFilesApp> createState() => _MetroFilesAppState();
}

class _MetroFilesAppState extends State<MetroFilesApp>
    with WidgetsBindingObserver
    implements MetroBackHandler {
  static final Map<String, List<FileSystemEntity>> _dirCache = {};

  Directory? _currentDir;
  String? _activeVolumeRoot;
  String? _activeVolumeName;
  List<({String name, String path, String kind, int totalBytes, int usedBytes})>
      _volumes = const [];
  bool _hasPermission = true;
  List<FileSystemEntity> _entries = [];
  bool _isLoadingDir = false;
  bool _selectMode = false;
  bool _gridView = false;
  final Set<String> _selectedPaths = {};
  List<String> _clipboardPaths = [];
  bool _clipboardCut = false;
  String? _viewingPhotoPath;
  String? _renamingPath;
  final TextEditingController _renameCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  final Map<String, Uint8List?> _apkIconCache = {};
  final Map<String, ResizeImage> _apkProviderCache = {};
  final Map<String, ResizeImage> _imgProviderCache = {};
  final Set<String> _loadingApkIcons = {};
  final Map<String, FileStat> _statCache = {};
  final Map<String, int> _folderCountCache = {};
  final ValueNotifier<int> _metaVersion = ValueNotifier<int>(0);
  final ValueNotifier<int> _apkVersion = ValueNotifier<int>(0);
  Map<String, String>? _moreInfoData;
  bool _opRunning = false;
  bool _opHidden = false;
  bool _keepScreenOn = true;
  String _opTitle = '';
  String _opCurrentName = '';
  double _opProgress = 0.0;
  String _opDetail = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initRoot();
  }

  @override
  void dispose() {
    if (_opRunning) {
      PlatformBridge.setKeepScreenOn(false);
    }
    _renameCtrl.dispose();
    _searchCtrl.dispose();
    _metaVersion.dispose();
    _apkVersion.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStorageState();
    }
  }

  Future<void> _initRoot() async {
    await _refreshStorageState();
  }

  Future<void> _refreshVolumesOnly() async {
    final perm = await PlatformBridge.hasStoragePermission();
    final vols = await PlatformBridge.getStorageVolumes();
    if (!mounted) return;
    setState(() {
      _hasPermission = perm;
      _volumes = vols;
    });
  }

  Future<void> _refreshStorageState() async {
    final perm = await PlatformBridge.hasStoragePermission();
    final vols = await PlatformBridge.getStorageVolumes();

    if (!mounted) return;
    setState(() {
      _hasPermission = perm;
      _volumes = vols;
    });

    if (_currentDir != null) {
      _openDir(_currentDir!);
    }
  }

  void _openVolume(
    ({String name, String path, String kind, int totalBytes, int usedBytes}) vol,
  ) {
    _activeVolumeRoot = vol.path;
    _activeVolumeName = vol.name;
    _openDir(Directory(vol.path));
  }

  @override
  bool handleBack() {
    if (_moreInfoData != null) {
      setState(() => _moreInfoData = null);
      return true;
    }
    if (_renamingPath != null) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _renamingPath = null);
      return true;
    }
    if (_viewingPhotoPath != null) {
      setState(() => _viewingPhotoPath = null);
      return true;
    }
    if (_selectMode) {
      setState(() {
        _selectMode = false;
        _selectedPaths.clear();
      });
      return true;
    }
    if (_currentDir != null) {
      _navigateUp();
      return true;
    }
    return false;
  }

  void _navigateUp() {
    if (_currentDir == null) return;
    if (_activeVolumeRoot != null && _currentDir!.path == _activeVolumeRoot) {
      setState(() {
        _currentDir = null;
        _activeVolumeRoot = null;
        _activeVolumeName = null;
        _entries = [];
        _selectedPaths.clear();
        _selectMode = false;
      });
      _refreshVolumesOnly();
      return;
    }
    _openDir(_currentDir!.parent);
  }

  Future<void> _openDir(Directory dir) async {
    final cached = _dirCache[dir.path];
    setState(() {
      _currentDir = dir;
      _selectedPaths.clear();
      _selectMode = false;
      _searchQuery = '';
      _searchCtrl.clear();
      if (cached != null) {
        _entries = cached;
        _isLoadingDir = false;
      } else {
        _entries = [];
        _isLoadingDir = true;
      }
    });

    try {
      final list = await dir.list(followLinks: false).toList();
      list.sort((a, b) {
        final aDir = a is Directory ? 0 : 1;
        final bDir = b is Directory ? 0 : 1;
        if (aDir != bDir) return aDir.compareTo(bDir);
        return a.path.toLowerCase().compareTo(b.path.toLowerCase());
      });
      _dirCache[dir.path] = list;
      _preloadEntryMeta(dir.path, list);
      if (!mounted || _currentDir?.path != dir.path) return;
      setState(() {
        _entries = list;
        _isLoadingDir = false;
      });
    } catch (_) {
      if (mounted && _currentDir?.path == dir.path) {
        setState(() => _isLoadingDir = false);
      }
    }
  }

  Future<void> _preloadEntryMeta(
    String dirPath,
    List<FileSystemEntity> list,
  ) async {
    int updated = 0;
    for (final e in list) {
      if (!mounted || _currentDir?.path != dirPath) return;
      if (!_statCache.containsKey(e.path)) {
        try {
          _statCache[e.path] = await e.stat();
          updated++;
        } catch (_) {}
      }
      if (e is Directory && !_folderCountCache.containsKey(e.path)) {
        try {
          final count = await e.list(followLinks: false).length;
          _folderCountCache[e.path] = count;
          updated++;
        } catch (_) {}
      }
      if (updated >= 16) {
        updated = 0;
        if (mounted) _metaVersion.value++;
      }
    }
    if (mounted && updated > 0 && _currentDir?.path == dirPath) {
      _metaVersion.value++;
    }
  }

  static String _categoryFor(String path, bool isDir) {
    if (isDir) return 'Directory / Folder';
    final lower = path.toLowerCase();
    final dot = lower.lastIndexOf('.');
    final ext = dot >= 0 ? lower.substring(dot + 1) : '';
    return switch (ext) {
      'apk' || 'aab' || 'xapk' => 'Android Package',
      'exe' || 'msi' || 'bat' || 'cmd' || 'dll' => 'Windows Executable',
      'deb' || 'rpm' || 'appimage' || 'snap' || 'flatpak' || 'so' || 'elf' =>
        'Linux Package / Binary',
      'iso' || 'img' || 'dmg' || 'vhd' || 'vhdx' => 'Disk Image',
      'jpg' || 'jpeg' || 'png' || 'webp' || 'gif' || 'bmp' || 'svg' || 'heic' =>
        'Image File',
      'mp4' || 'mkv' || 'avi' || 'mov' || 'webm' || '3gp' || 'flv' =>
        'Video File',
      'mp3' || 'wav' || 'flac' || 'aac' || 'm4a' || 'ogg' || 'opus' =>
        'Audio File',
      'zip' || 'tar' || 'gz' || 'tgz' || 'rar' || '7z' || 'bz2' || 'xz' =>
        'Archive / Compressed',
      'pdf' || 'doc' || 'docx' || 'xls' || 'xlsx' || 'ppt' || 'pptx' ||
      'txt' || 'md' || 'rtf' || 'csv' =>
        'Document',
      'dart' || 'kt' || 'java' || 'py' || 'js' || 'ts' || 'c' || 'cpp' ||
      'rs' || 'go' || 'sh' || 'json' || 'xml' || 'yaml' || 'yml' || 'html' ||
      'css' =>
        'Source Code / Config',
      _ => 'File',
    };
  }

  static String _formatTimestamp(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} '
        '${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }

  Future<void> _openMoreInfo([String? targetPath]) async {
    final path = targetPath ??
        (_selectedPaths.length == 1 ? _selectedPaths.first : null);
    if (path == null) return;
    final name = path.split(Platform.pathSeparator).last;
    final isDir = FileSystemEntity.typeSync(path) == FileSystemEntityType.directory;
    final stat = await FileStat.stat(path);
    final dot = name.lastIndexOf('.');
    final ext = !isDir && dot >= 0 ? name.substring(dot + 1).toUpperCase() : '';

    String sizeText = '${_formatBytes(stat.size)} (${stat.size} bytes)';
    String? itemCountText;
    String sha256Text = isDir ? 'N/A (folder)' : 'calculating...';

    if (isDir) {
      int totalBytes = 0;
      int fileCount = 0;
      int dirCount = 0;
      try {
        await for (final ent in Directory(path).list(
          recursive: true,
          followLinks: false,
        )) {
          if (ent is File) {
            fileCount++;
            totalBytes += await ent.length();
          } else if (ent is Directory) {
            dirCount++;
          }
        }
      } catch (_) {}
      sizeText = '${_formatBytes(totalBytes)} ($totalBytes bytes)';
      itemCountText = '$fileCount files, $dirCount subfolders';
    }

    if (!mounted) return;
    setState(() {
      _selectMode = false;
      _selectedPaths.clear();
      _moreInfoData = {
        'Name': name,
        'Category': _categoryFor(path, isDir),
        'Type': isDir ? 'Directory' : (ext.isEmpty ? 'Unknown' : '.$ext'),
        'Size': sizeText,
        if (itemCountText != null) 'Contents': itemCountText,
        'Modified': _formatTimestamp(stat.modified),
        'Changed': _formatTimestamp(stat.changed),
        'Accessed': _formatTimestamp(stat.accessed),
        'Permissions': '${stat.modeString()} (0${(stat.mode & 0xFFF).toRadixString(8)})',
        'Path': path,
        if (!isDir) 'SHA-256': sha256Text,
      };
    });

    if (!isDir && stat.size <= 50 * 1024 * 1024) {
      try {
        final digest = await sha256.bind(File(path).openRead()).first;
        if (mounted && _moreInfoData != null && _moreInfoData!['Path'] == path) {
          setState(() {
            _moreInfoData = {
              ..._moreInfoData!,
              'SHA-256': digest.toString(),
            };
          });
        }
      } catch (_) {}
    } else if (!isDir && mounted && _moreInfoData != null) {
      setState(() {
        _moreInfoData = {
          ..._moreInfoData!,
          'SHA-256': 'Skipped (> 50 MB)',
        };
      });
    }
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<List<({File file, String relPath, int size})>> _collectFiles(
    String srcPath,
    String baseName,
  ) async {
    final out = <({File file, String relPath, int size})>[];
    final type = FileSystemEntity.typeSync(srcPath);
    if (type == FileSystemEntityType.file) {
      final f = File(srcPath);
      final len = await f.length();
      out.add((file: f, relPath: baseName, size: len));
    } else if (type == FileSystemEntityType.directory) {
      final dir = Directory(srcPath);
      await for (final ent in dir.list(recursive: true, followLinks: false)) {
        if (ent is File) {
          final rel = ent.path.substring(srcPath.length + 1);
          final len = await ent.length();
          out.add((
            file: ent,
            relPath: '$baseName${Platform.pathSeparator}$rel',
            size: len,
          ));
        }
      }
    }
    return out;
  }

  Future<void> _copyFileChunked(
    File src,
    File dest,
    void Function(int chunkBytes) onChunk,
  ) async {
    await dest.parent.create(recursive: true);
    final rafIn = await src.open();
    final rafOut = await dest.open(mode: FileMode.write);
    try {
      const int chunkSize = 256 * 1024;
      while (true) {
        final data = await rafIn.read(chunkSize);
        if (data.isEmpty) break;
        await rafOut.writeFrom(data);
        onChunk(data.length);
      }
    } finally {
      await rafIn.close();
      await rafOut.close();
    }
  }

  Future<void> _paste() async {
    if (_currentDir == null || _clipboardPaths.isEmpty || _opRunning) return;
    final sources = List<String>.from(_clipboardPaths);
    final isCut = _clipboardCut;
    final destRoot = _currentDir!;

    setState(() {
      _opRunning = true;
      _opHidden = false;
      _opTitle = isCut ? 'Moving...' : 'Copying...';
      _opCurrentName = 'calculating size...';
      _opProgress = 0.0;
      _opDetail = '';
    });
    if (_keepScreenOn) {
      PlatformBridge.setKeepScreenOn(true);
    }

    try {
      final allFiles = <({File file, String relPath, int size})>[];
      for (final srcPath in sources) {
        final name = srcPath.split(Platform.pathSeparator).last;
        allFiles.addAll(await _collectFiles(srcPath, name));
      }

      int totalBytes = 0;
      for (final item in allFiles) {
        totalBytes += item.size;
      }
      if (totalBytes <= 0) totalBytes = 1;

      int doneBytes = 0;
      int lastUiMs = 0;

      for (final item in allFiles) {
        final destPath = '${destRoot.path}${Platform.pathSeparator}${item.relPath}';
        final destFile = File(destPath);
        if (mounted) {
          setState(() {
            _opCurrentName = item.relPath.split(Platform.pathSeparator).last;
          });
        }

        bool movedViaRename = false;
        if (isCut) {
          try {
            await destFile.parent.create(recursive: true);
            await item.file.rename(destPath);
            doneBytes += item.size;
            movedViaRename = true;
          } catch (_) {
            movedViaRename = false;
          }
        }

        if (!movedViaRename) {
          await _copyFileChunked(item.file, destFile, (chunk) {
            doneBytes += chunk;
            final now = DateTime.now().millisecondsSinceEpoch;
            if (mounted && now - lastUiMs >= 60) {
              lastUiMs = now;
              setState(() {
                _opProgress = (doneBytes / totalBytes).clamp(0.0, 1.0);
                _opDetail =
                    '${_formatBytes(doneBytes)} / ${_formatBytes(totalBytes)}';
              });
            }
          });
          if (isCut) {
            try {
              await item.file.delete();
            } catch (_) {}
          }
        } else if (mounted) {
          setState(() {
            _opProgress = (doneBytes / totalBytes).clamp(0.0, 1.0);
            _opDetail =
                '${_formatBytes(doneBytes)} / ${_formatBytes(totalBytes)}';
          });
        }
      }

      if (isCut) {
        for (final srcPath in sources) {
          try {
            if (FileSystemEntity.typeSync(srcPath) ==
                FileSystemEntityType.directory) {
              await Directory(srcPath).delete(recursive: true);
            }
          } catch (_) {}
        }
        _clipboardPaths.clear();
      }
    } catch (_) {} finally {
      PlatformBridge.setKeepScreenOn(false);
      if (mounted) {
        setState(() {
          _opRunning = false;
          _opHidden = false;
          _opProgress = 1.0;
        });
        if (_currentDir != null) _openDir(_currentDir!);
        _refreshVolumesOnly();
      }
    }
  }

  Future<void> _deleteSelected() async {
    if (_selectedPaths.isEmpty || _opRunning) return;
    final targets = _selectedPaths.toList();

    setState(() {
      _opRunning = true;
      _opHidden = false;
      _opTitle = 'Deleting...';
      _opCurrentName = 'scanning...';
      _opProgress = 0.0;
      _opDetail = '';
    });
    if (_keepScreenOn) {
      PlatformBridge.setKeepScreenOn(true);
    }

    try {
      final filesToDelete = <File>[];
      final dirsToDelete = <Directory>[];

      for (final path in targets) {
        final type = FileSystemEntity.typeSync(path);
        if (type == FileSystemEntityType.file) {
          filesToDelete.add(File(path));
        } else if (type == FileSystemEntityType.directory) {
          final dir = Directory(path);
          await for (final ent in dir.list(recursive: true, followLinks: false)) {
            if (ent is File) {
              filesToDelete.add(ent);
            }
          }
          dirsToDelete.add(dir);
        }
      }

      final total = (filesToDelete.length + dirsToDelete.length).clamp(1, 1 << 30);
      int done = 0;
      int lastUiMs = 0;

      for (final f in filesToDelete) {
        try {
          await f.delete();
        } catch (_) {}
        done++;
        final now = DateTime.now().millisecondsSinceEpoch;
        if (mounted && (now - lastUiMs >= 60 || done == total)) {
          lastUiMs = now;
          setState(() {
            _opCurrentName = f.path.split(Platform.pathSeparator).last;
            _opProgress = (done / total).clamp(0.0, 1.0);
            _opDetail = '$done / $total items';
          });
        }
      }

      for (final d in dirsToDelete) {
        try {
          await d.delete(recursive: true);
        } catch (_) {}
        done++;
        if (mounted) {
          setState(() {
            _opCurrentName = d.path.split(Platform.pathSeparator).last;
            _opProgress = (done / total).clamp(0.0, 1.0);
            _opDetail = '$done / $total items';
          });
        }
      }
    } catch (_) {} finally {
      PlatformBridge.setKeepScreenOn(false);
      if (mounted) {
        setState(() {
          _opRunning = false;
          _opHidden = false;
          _opProgress = 1.0;
        });
        if (_currentDir != null) _openDir(_currentDir!);
        _refreshVolumesOnly();
      }
    }
  }

  void _startRenameSelected() {
    if (_selectedPaths.length != 1) return;
    final path = _selectedPaths.first;
    final name = path.split(Platform.pathSeparator).last;
    setState(() {
      _renamingPath = path;
      _renameCtrl.text = name;
      _selectMode = false;
      _selectedPaths.clear();
    });
  }

  Future<void> _commitRename() async {
    final oldPath = _renamingPath;
    final newName = _renameCtrl.text.trim();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _renamingPath = null);
    if (oldPath == null || newName.isEmpty) return;
    final parent = File(oldPath).parent.path;
    final newPath = '$parent${Platform.pathSeparator}$newName';
    if (newPath == oldPath) return;
    try {
      final type = FileSystemEntity.typeSync(oldPath);
      if (type == FileSystemEntityType.directory) {
        await Directory(oldPath).rename(newPath);
      } else if (type == FileSystemEntityType.file) {
        await File(oldPath).rename(newPath);
      }
    } catch (_) {}
    if (_currentDir != null) _openDir(_currentDir!);
    _refreshVolumesOnly();
  }

  Future<void> _createFolder() async {
    if (_currentDir == null) return;
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: widget.palette.chrome,
        title: Text('New folder', style: TextStyle(color: widget.palette.onChrome)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.black),
          decoration: widget.palette.fieldDecoration(hintText: 'folder name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('cancel')),
          TextButton(onPressed: () => Navigator.pop(context, ctrl.text.trim()), child: const Text('create')),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      await Directory('${_currentDir!.path}${Platform.pathSeparator}$name').create();
      _openDir(_currentDir!);
    }
  }

  static bool _isImage(String path) {
    final l = path.toLowerCase();
    return l.endsWith('.jpg') ||
        l.endsWith('.jpeg') ||
        l.endsWith('.png') ||
        l.endsWith('.webp') ||
        l.endsWith('.gif') ||
        l.endsWith('.bmp');
  }

  Future<void> _loadApkIcon(String path) async {
    if (_apkIconCache.containsKey(path) ||
        _loadingApkIcons.contains(path) ||
        _loadingApkIcons.length >= 3) {
      return;
    }
    _loadingApkIcons.add(path);
    final bytes = await PlatformBridge.getApkIcon(path);
    _loadingApkIcons.remove(path);
    final valid = (bytes != null && bytes.isNotEmpty) ? bytes : null;
    _apkIconCache[path] = valid;
    if (valid != null) {
      _apkProviderCache[path] = ResizeImage(
        MemoryImage(valid),
        width: 96,
        height: 96,
      );
    }
    if (mounted) _apkVersion.value++;
  }

  Widget _buildFilePreview(FileSystemEntity e, WP81Palette p, {double size = 40}) {
    final iconSize = size * 0.54;
    if (e is Directory) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: p.accent,
          borderRadius: BorderRadius.circular(size > 48 ? 10 : 6),
        ),
        alignment: Alignment.center,
        child: Icon(Icons.folder, color: Colors.white, size: iconSize),
      );
    }

    final path = e.path;
    final lower = path.toLowerCase();
    final dotIdx = lower.lastIndexOf('.');
    final ext = dotIdx >= 0 ? lower.substring(dotIdx + 1) : '';

    if (_isImage(path)) {
      final imgProvider = _imgProviderCache.putIfAbsent(
        path,
        () => ResizeImage(FileImage(File(path)), width: 120),
      );
      return ClipRRect(
        borderRadius: BorderRadius.circular(size > 48 ? 10 : 6),
        clipBehavior: Clip.hardEdge,
        child: Container(
          width: size,
          height: size,
          color: p.chrome,
          child: Image(
            image: imgProvider,
            width: size,
            height: size,
            gaplessPlayback: true,
            filterQuality: FilterQuality.low,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                Icon(Icons.image_outlined, color: p.accent, size: iconSize),
          ),
        ),
      );
    }

    if (ext == 'apk') {
      if (!_apkIconCache.containsKey(path)) {
        _loadApkIcon(path);
      }
      return ValueListenableBuilder<int>(
        valueListenable: _apkVersion,
        builder: (_, __, ___) {
          final provider = _apkProviderCache[path];
          return ClipRRect(
            borderRadius: BorderRadius.circular(size > 48 ? 10 : 6),
            clipBehavior: Clip.hardEdge,
            child: Container(
              width: size,
              height: size,
              color: provider != null
                  ? Colors.transparent
                  : const Color(0xFF2E7D32),
              alignment: Alignment.center,
              child: provider != null
                  ? Image(
                      image: provider,
                      width: size,
                      height: size,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.low,
                      fit: BoxFit.contain,
                    )
                  : Icon(Icons.android, color: Colors.white, size: iconSize),
            ),
          );
        },
      );
    }

    final (IconData icon, Color bg) = switch (ext) {
      'pdf' => (Icons.picture_as_pdf_outlined, const Color(0xFFD32F2F)),
      'doc' || 'docx' || 'rtf' || 'odt' =>
        (Icons.description_outlined, const Color(0xFF1976D2)),
      'xls' || 'xlsx' || 'csv' || 'ods' =>
        (Icons.table_chart_outlined, const Color(0xFF388E3C)),
      'ppt' || 'pptx' || 'odp' =>
        (Icons.slideshow_outlined, const Color(0xFFE64A19)),
      'txt' || 'md' || 'log' =>
        (Icons.article_outlined, const Color(0xFF546E7A)),
      'mp3' || 'wav' || 'flac' || 'aac' || 'm4a' || 'ogg' || 'opus' =>
        (Icons.music_note, const Color(0xFF8E24AA)),
      'mp4' || 'mkv' || 'avi' || 'mov' || 'webm' || '3gp' =>
        (Icons.videocam_outlined, const Color(0xFFC2185B)),
      'zip' || 'tar' || 'gz' || 'tgz' || 'rar' || '7z' || 'bz2' || 'xz' =>
        (Icons.folder_zip_outlined, const Color(0xFFF57C00)),
      'json' || 'xml' || 'yaml' || 'yml' || 'html' || 'css' || 'js' ||
      'dart' || 'kt' || 'py' || 'sh' =>
        (Icons.code, const Color(0xFF00838F)),
      _ => (Icons.insert_drive_file_outlined, p.chrome),
    };

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size > 48 ? 10 : 6),
      ),
      alignment: Alignment.center,
      child: icon == Icons.insert_drive_file_outlined && ext.isNotEmpty
          ? Text(
              ext.length > 4 ? ext.substring(0, 4).toUpperCase() : ext.toUpperCase(),
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: size > 48 ? 12 : 10,
                fontWeight: FontWeight.w700,
                color: p.foreground,
              ),
            )
          : Icon(
              icon,
              color: bg == p.chrome ? p.foregroundSubtle : Colors.white,
              size: iconSize,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = WP81PaletteScope.maybeOf(context) ?? widget.palette;
    final navBottom = MediaQuery.viewPaddingOf(context).bottom;
    final bottomBarOffset = navBottom > 28 ? navBottom + 10.0 : 14.0;

    if (_viewingPhotoPath != null) {
      return Container(
        color: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: Image.file(File(_viewingPhotoPath!)),
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => setState(() => _viewingPhotoPath = null),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      color: p.background,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FILES',
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: p.foreground,
                  ),
                ),
                Row(
                  children: [
                    if (_currentDir != null)
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(Icons.arrow_upward, color: p.accent),
                        onPressed: _navigateUp,
                      ),
                    if (_currentDir != null) const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _currentDir == null
                                ? 'storage'
                                : (_currentDir!.path == _activeVolumeRoot
                                    ? (_activeVolumeName ?? 'storage')
                                    : _currentDir!.path
                                        .split(Platform.pathSeparator)
                                        .last),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'SegoeUI',
                              fontSize: 34,
                              fontWeight: FontWeight.w300,
                              height: 1.05,
                              color: p.foreground,
                            ),
                          ),
                          if (_currentDir != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                _currentDir!.path,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'SegoeUI',
                                  fontSize: 11.5,
                                  color: p.foregroundSubtle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_currentDir != null)
                      IconButton(
                        icon: Icon(
                          _gridView
                              ? Icons.view_list_rounded
                              : Icons.grid_view_rounded,
                          color: p.accent,
                          size: 24,
                        ),
                        tooltip: _gridView ? 'List view' : 'Grid view',
                        onPressed: () => setState(() => _gridView = !_gridView),
                      ),
                  ],
                ),
                if (_currentDir != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.chrome,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: p.foreground.withValues(alpha: 0.08),
                      ),
                    ),
                    child: TextField(
                      controller: _searchCtrl,
                      style: TextStyle(
                        color: p.foreground,
                        fontFamily: 'SegoeUI',
                        fontSize: 14,
                      ),
                      cursorColor: p.accent,
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 9),
                        hintText: 'search in folder...',
                        hintStyle: TextStyle(
                          color: p.foregroundSubtle,
                          fontFamily: 'SegoeUI',
                          fontSize: 13.5,
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 18,
                          color: p.foregroundSubtle,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: p.foregroundSubtle,
                                ),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                      ),
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                  ),
                ],
                if (_renamingPath != null) ...[
                  const SizedBox(height: 8),
                  Container(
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
                          'rename',
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: p.accent,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _renameCtrl,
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
                            hintText: 'new name',
                            hintStyle: TextStyle(color: p.foregroundSubtle),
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
                                setState(() => _renamingPath = null);
                              },
                              child: Text(
                                'cancel',
                                style: TextStyle(color: p.foregroundSubtle),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: _commitRename,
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
                ],
                if (_opRunning && _opHidden) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => setState(() => _opHidden = false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: p.chrome,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: p.accent, width: 1.2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '$_opTitle ${(_opProgress * 100).round()}%',
                                style: TextStyle(
                                  fontFamily: 'SegoeUI',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: p.foreground,
                                ),
                              ),
                              Text(
                                'tap to show',
                                style: TextStyle(
                                  fontFamily: 'SegoeUI',
                                  fontSize: 11.5,
                                  color: p.accent,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: _opProgress,
                            backgroundColor: p.foreground.withValues(alpha: 0.14),
                            color: p.accent,
                            minHeight: 4,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (!_hasPermission) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    color: p.chrome,
                    child: Row(
                      children: [
                        Icon(Icons.folder_off_outlined, color: p.accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'All files access is needed to browse Internal Storage, SD card, and USB OTG.',
                            style: TextStyle(
                              fontFamily: 'SegoeUI',
                              fontSize: 12.5,
                              color: p.foreground,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: PlatformBridge.requestStoragePermission,
                          style: TextButton.styleFrom(
                            backgroundColor: p.accent,
                            foregroundColor: Colors.white,
                            shape: const RoundedRectangleBorder(),
                          ),
                          child: const Text('grant'),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _currentDir == null
                ? ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      18,
                      0,
                      18,
                      bottomBarOffset + 76,
                    ),
                    itemCount: _volumes.length,
                    itemBuilder: (_, idx) {
                      final vol = _volumes[idx];
                      final icon = switch (vol.kind) {
                        'sdcard' => Icons.sd_storage_outlined,
                        'otg' => Icons.usb,
                        'app' => Icons.folder_special_outlined,
                        _ => Icons.smartphone,
                      };
                      return InkWell(
                        onTap: () => _openVolume(vol),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                color: p.accent,
                                alignment: Alignment.center,
                                child: Icon(icon, color: Colors.white, size: 22),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      vol.name,
                                      style: TextStyle(
                                        fontFamily: 'SegoeUI',
                                        fontSize: 18,
                                        color: p.foreground,
                                      ),
                                    ),
                                    Text(
                                      vol.path,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'SegoeUI',
                                        fontSize: 12,
                                        color: p.foregroundSubtle,
                                      ),
                                    ),
                                    if (vol.totalBytes > 0) ...[
                                      const SizedBox(height: 6),
                                      () {
                                        final ratio =
                                            (vol.usedBytes / vol.totalBytes)
                                                .clamp(0.0, 1.0);
                                        const warnColor = Color(0xFFFA6800);
                                        const dangerColor = Color(0xFFE51400);
                                        final barColor = ratio < 0.50
                                            ? p.accent
                                            : ratio < 0.80
                                                ? Color.lerp(
                                                    p.accent,
                                                    warnColor,
                                                    (ratio - 0.50) / 0.30,
                                                  )!
                                                : Color.lerp(
                                                    warnColor,
                                                    dangerColor,
                                                    ((ratio - 0.80) / 0.15)
                                                        .clamp(0.0, 1.0),
                                                  )!;
                                        return Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(3),
                                              child: LinearProgressIndicator(
                                                value: ratio,
                                                backgroundColor: p.foreground
                                                    .withValues(alpha: 0.14),
                                                color: barColor,
                                                minHeight: 5,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${_formatBytes(vol.usedBytes)} / ${_formatBytes(vol.totalBytes)} used',
                                              style: TextStyle(
                                                fontFamily: 'SegoeUI',
                                                fontSize: 11.5,
                                                color: ratio >= 0.85
                                                    ? dangerColor
                                                    : p.foregroundSubtle,
                                              ),
                                            ),
                                          ],
                                        );
                                      }(),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  )
                : _isLoadingDir
                ? _buildSkeletonView(p, bottomBarOffset)
                : () {
                    final q = _searchQuery.trim().toLowerCase();
                    final visibleEntries = q.isEmpty
                        ? _entries
                        : _entries
                            .where((e) => e.path
                                .split(Platform.pathSeparator)
                                .last
                                .toLowerCase()
                                .contains(q))
                            .toList();
                    if (visibleEntries.isEmpty) {
                      return Center(
                        child: Text(
                          q.isEmpty
                              ? 'this folder is empty'
                              : 'no files match "$_searchQuery"',
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 18,
                            color: p.foregroundSubtle,
                          ),
                        ),
                      );
                    }
                    if (_gridView) {
                      return GridView.builder(
                        padding: EdgeInsets.fromLTRB(
                          14,
                          8,
                          14,
                          bottomBarOffset + 76,
                        ),
                        physics: const ClampingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        addAutomaticKeepAlives: false,
                        addRepaintBoundaries: false,
                        cacheExtent: 640.0,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 0.72,
                        ),
                        itemCount: visibleEntries.length,
                        itemBuilder: (context, idx) {
                          final e = visibleEntries[idx];
                          final isDir = e is Directory;
                          final name = e.path.split(Platform.pathSeparator).last;
                          final selected = _selectedPaths.contains(e.path);

                          return RepaintBoundary(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                if (_selectMode) {
                                  setState(() {
                                    if (selected) {
                                      _selectedPaths.remove(e.path);
                                      if (_selectedPaths.isEmpty) {
                                        _selectMode = false;
                                      }
                                    } else {
                                      _selectedPaths.add(e.path);
                                    }
                                  });
                                  return;
                                }
                                if (isDir) {
                                  _openDir(e);
                                } else {
                                  PlatformBridge.openFile(e.path);
                                }
                              },
                              onLongPress: () {
                                setState(() {
                                  _selectMode = true;
                                  _selectedPaths.add(e.path);
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? p.accent.withValues(alpha: 0.22)
                                      : p.chrome.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(8),
                                  border: selected
                                      ? Border.all(color: p.accent, width: 1.5)
                                      : null,
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        _buildFilePreview(e, p, size: 42),
                                        const SizedBox(height: 4),
                                        Flexible(
                                          child: Text(
                                            name,
                                            maxLines: 2,
                                            textAlign: TextAlign.center,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'SegoeUI',
                                              fontSize: 10.5,
                                              height: 1.15,
                                              fontWeight: FontWeight.w400,
                                              color: p.foreground,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (selected)
                                      Positioned(
                                        top: 0,
                                        right: 0,
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => _openMoreInfo(e.path),
                                          child: Container(
                                            padding: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              color: p.accentOpposite,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: const Icon(
                                              Icons.info_outline_rounded,
                                              size: 14,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    }
                    return ListView.builder(
                      padding: EdgeInsets.fromLTRB(
                        18,
                        0,
                        18,
                        bottomBarOffset + 76,
                      ),
                      physics: const ClampingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      itemExtent: 64.0,
                      addAutomaticKeepAlives: false,
                      addRepaintBoundaries: false,
                      cacheExtent: 640.0,
                      itemCount: visibleEntries.length,
                      itemBuilder: (context, idx) {
                        final e = visibleEntries[idx];
                        final isDir = e is Directory;
                        final name = e.path.split(Platform.pathSeparator).last;
                        final selected = _selectedPaths.contains(e.path);

                        return RepaintBoundary(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              if (_selectMode) {
                                setState(() {
                                  if (selected) {
                                    _selectedPaths.remove(e.path);
                                    if (_selectedPaths.isEmpty) {
                                      _selectMode = false;
                                    }
                                  } else {
                                    _selectedPaths.add(e.path);
                                  }
                                });
                                return;
                              }
                              if (isDir) {
                                _openDir(e);
                              } else {
                                PlatformBridge.openFile(e.path);
                              }
                            },
                            onLongPress: () {
                              setState(() {
                                _selectMode = true;
                                _selectedPaths.add(e.path);
                              });
                            },
                            child: Container(
                              color: selected
                                  ? p.accent.withValues(alpha: 0.22)
                                  : null,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  _buildFilePreview(e, p),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'SegoeUI',
                                            fontSize: 17,
                                            fontWeight: FontWeight.w400,
                                            color: p.foreground,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        ValueListenableBuilder<int>(
                                          valueListenable: _metaVersion,
                                          builder: (_, __, ___) {
                                            final stat = _statCache[e.path];
                                            String sub;
                                            if (isDir) {
                                              final cnt =
                                                  _folderCountCache[e.path];
                                              sub = cnt != null
                                                  ? 'Folder • $cnt ${cnt == 1 ? 'item' : 'items'}'
                                                  : 'Folder';
                                            } else {
                                              final dot = name.lastIndexOf('.');
                                              final ext = dot >= 0
                                                  ? name
                                                      .substring(dot + 1)
                                                      .toUpperCase()
                                                  : 'FILE';
                                              sub = stat != null
                                                  ? '${_formatBytes(stat.size)} • $ext'
                                                  : ext;
                                            }
                                            return Text(
                                              sub,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: 'SegoeUI',
                                                fontSize: 12,
                                                color: p.foregroundSubtle,
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (selected)
                                    GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => _openMoreInfo(e.path),
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          left: 10,
                                          right: 4,
                                        ),
                                        child: Icon(
                                          Icons.info_outline_rounded,
                                          color: p.accentOpposite,
                                          size: 24,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  }(),
          ),
        ],
      ),
      if (_currentDir != null)
        Positioned(
          left: 16,
          right: 16,
          bottom: bottomBarOffset,
          child: _buildFloatingActionBar(p),
        ),
      if (_moreInfoData != null) _buildMoreInfoOverlay(p),
      if (_opRunning && !_opHidden)
        Container(
          color: Colors.black.withValues(alpha: 0.55),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.chrome,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.accent, width: 1.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _opTitle,
                      style: TextStyle(
                        fontFamily: 'SegoeUI',
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: p.foreground,
                      ),
                    ),
                    Text(
                      '${(_opProgress * 100).round()}%',
                      style: TextStyle(
                        fontFamily: 'SegoeUI',
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: p.accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _opCurrentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 13,
                    color: p.foregroundSubtle,
                  ),
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: _opProgress,
                  backgroundColor: p.foreground.withValues(alpha: 0.15),
                  color: p.accent,
                  minHeight: 6,
                ),
                if (_opDetail.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    _opDetail,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 12,
                      color: p.foregroundSubtle,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Switch(
                            value: _keepScreenOn,
                            activeThumbColor: p.accent,
                            onChanged: (val) {
                              setState(() => _keepScreenOn = val);
                              PlatformBridge.setKeepScreenOn(val);
                            },
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Keep screen on',
                              style: TextStyle(
                                fontFamily: 'SegoeUI',
                                fontSize: 13,
                                color: p.foreground,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _opHidden = true),
                      style: TextButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text('hide'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
  }

  Widget _buildSkeletonView(WP81Palette p, double bottomBarOffset) {
    final baseColor = p.chrome.withValues(alpha: 0.65);
    if (_gridView) {
      return GridView.builder(
        padding: EdgeInsets.fromLTRB(14, 8, 14, bottomBarOffset + 76),
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 5,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.72,
        ),
        itemCount: 20,
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: baseColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.foreground.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                height: 8,
                width: 44,
                decoration: BoxDecoration(
                  color: p.foreground.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(18, 4, 18, bottomBarOffset + 76),
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 10,
      itemBuilder: (_, idx) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: baseColor,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Container(
                height: 14,
                margin: EdgeInsets.only(right: (idx % 3) * 32.0 + 24.0),
                decoration: BoxDecoration(
                  color: baseColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMoreInfoOverlay(WP81Palette p) {
    final data = _moreInfoData!;
    return Container(
      color: Colors.black.withValues(alpha: 0.60),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxHeight: 520),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: p.chrome,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.accent, width: 1.5),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline_rounded, color: p.accent, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'properties',
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 22,
                      fontWeight: FontWeight.w300,
                      color: p.foreground,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: p.foregroundSubtle),
                  onPressed: () => setState(() => _moreInfoData = null),
                ),
              ],
            ),
            const Divider(height: 14),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final entry in data.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.key.toUpperCase(),
                            style: TextStyle(
                              fontFamily: 'SegoeUI',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: p.accent,
                            ),
                          ),
                          const SizedBox(height: 2),
                          SelectableText(
                            entry.value,
                            style: TextStyle(
                              fontFamily: 'SegoeUI',
                              fontSize: 13.5,
                              color: p.foreground,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingActionBar(WP81Palette p) {
    final actions = _selectMode
        ? [
            (
              label: 'copy',
              icon: Icons.copy_rounded,
              onTap: () {
                _clipboardPaths = _selectedPaths.toList();
                _clipboardCut = false;
                setState(() => _selectMode = false);
              },
            ),
            (
              label: 'cut',
              icon: Icons.content_cut_rounded,
              onTap: () {
                _clipboardPaths = _selectedPaths.toList();
                _clipboardCut = true;
                setState(() => _selectMode = false);
              },
            ),
            if (_selectedPaths.length == 1)
              (
                label: 'rename',
                icon: Icons.drive_file_rename_outline,
                onTap: _startRenameSelected,
              ),
            (
              label: 'delete',
              icon: Icons.delete_outline_rounded,
              onTap: _deleteSelected,
            ),
            (
              label: 'cancel',
              icon: Icons.close_rounded,
              onTap: () => setState(() {
                _selectMode = false;
                _selectedPaths.clear();
              }),
            ),
          ]
        : [
            (
              label: 'select',
              icon: Icons.checklist_rounded,
              onTap: () => setState(() => _selectMode = true),
            ),
            (
              label: 'new folder',
              icon: Icons.create_new_folder_outlined,
              onTap: _createFolder,
            ),
            if (_clipboardPaths.isNotEmpty)
              (
                label: 'paste',
                icon: Icons.content_paste_rounded,
                onTap: _paste,
              ),
          ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: p.chrome,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: p.foreground.withValues(alpha: 0.12),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final act in actions)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: act.onTap,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(act.icon, size: 22, color: p.accent),
                    const SizedBox(height: 2),
                    Text(
                      act.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'SegoeUI',
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: p.foreground,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
