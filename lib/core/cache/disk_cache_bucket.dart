import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter/foundation.dart';

/// 單一磁碟快取分區（例如 `covers` 或 `pages`）。
///
/// 特色：
/// 1. 持久化 `manifest.json`：冷啟動僅讀取單一索引檔（< 2ms），徹底廢除全目錄掃描。
/// 2. 嚴格 LRU 淘汰：超過 [maxBytes] 時將待刪檔案路徑交由背景 Isolate 刪除。
/// 3. 原子寫入：先寫入 `.tmp`（不阻塞 fsync）再 rename，確保檔案不半殘。
class DiskCacheBucket {
  static const String _manifestFileName = 'manifest.json';
  static const int _minValidBytes = 100;

  final Future<Directory> Function() resolveDir;
  final int maxBytes;

  Directory? _dir;
  Future<void>? _initFuture;
  bool _manifestHealthy = false;
  final LinkedHashMap<String, int> _index = LinkedHashMap();
  int _totalBytes = 0;

  Timer? _manifestSaveTimer;
  bool _manifestDirty = false;

  DiskCacheBucket({
    required this.resolveDir,
    required this.maxBytes,
  });

  Future<Directory> _getDir() async {
    if (_dir != null) return _dir!;
    final d = await resolveDir();
    if (!await d.exists()) {
      await d.create(recursive: true);
    }
    _dir = d;
    return d;
  }

  Future<void> _ensureReady() {
    return _initFuture ??= _loadManifest();
  }

  Future<void> _loadManifest() async {
    try {
      final dir = await _getDir();
      final manifestFile = File('${dir.path}/$_manifestFileName');
      if (!await manifestFile.exists()) {
        _manifestHealthy = false;
        return;
      }

      final raw = await manifestFile.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        _manifestHealthy = false;
        return;
      }

      _index.clear();
      _totalBytes = 0;
      for (final entry in decoded.entries) {
        final size = (entry.value as num?)?.toInt();
        if (size != null && size >= _minValidBytes) {
          _index[entry.key] = size;
          _totalBytes += size;
        }
      }
      _manifestHealthy = true;
    } catch (e) {
      debugPrint('[DiskCacheBucket] Failed to load manifest, starting fresh: $e');
      _index.clear();
      _totalBytes = 0;
      _manifestHealthy = false;
    }
  }

  void _touchLru(String key, int size) {
    final prev = _index.remove(key);
    if (prev != null) {
      _totalBytes = (_totalBytes - prev).clamp(0, 1 << 60);
    }
    _index[key] = size;
    _totalBytes += size;
    _scheduleManifestSave();
  }

  void _scheduleManifestSave() {
    _manifestDirty = true;
    _manifestSaveTimer?.cancel();
    _manifestSaveTimer = Timer(const Duration(milliseconds: 1500), () {
      unawaited(flushManifest());
    });
  }

  /// 立即將目前的 LRU 索引原子寫回 `manifest.json`。
  Future<void> flushManifest() async {
    _manifestSaveTimer?.cancel();
    _manifestSaveTimer = null;
    if (!_manifestDirty) return;
    _manifestDirty = false;

    try {
      final dir = await _getDir();
      final target = File('${dir.path}/$_manifestFileName');
      final tmp = File(
          '${dir.path}/$_manifestFileName.${DateTime.now().microsecondsSinceEpoch}.tmp');
      final encoded = jsonEncode(_index);
      await tmp.writeAsString(encoded, flush: false);
      if (await target.exists()) {
        try {
          await target.delete();
        } catch (_) {}
      }
      await tmp.rename(target.path);
      _manifestHealthy = true;
    } catch (e) {
      debugPrint('[DiskCacheBucket] flushManifest error: $e');
    }
  }

  Future<bool> isCached(String key) async {
    await _ensureReady();
    if (_index.containsKey(key)) return true;
    if (_manifestHealthy) return false;

    // 若 manifest 曾遺失或損毀，做單檔檢查自癒（絕不掃描整個目錄）
    final dir = await _getDir();
    final file = File('${dir.path}/$key');
    if (await file.exists()) {
      final len = await file.length();
      if (len >= _minValidBytes) {
        _touchLru(key, len);
        return true;
      }
    }
    return false;
  }

  Future<File?> getFile(String key) async {
    await _ensureReady();
    final indexedSize = _index[key];
    if (indexedSize == null && _manifestHealthy) return null;

    final dir = await _getDir();
    final file = File('${dir.path}/$key');
    if (await file.exists()) {
      final size = indexedSize ?? await file.length();
      if (size >= _minValidBytes) {
        _touchLru(key, size);
        return file;
      }
    }

    if (indexedSize != null) {
      _index.remove(key);
      _totalBytes = (_totalBytes - indexedSize).clamp(0, 1 << 60);
      _scheduleManifestSave();
    }
    return null;
  }

  Future<Uint8List?> getBytes(String key) async {
    final file = await getFile(key);
    if (file == null) return null;
    try {
      final bytes = await file.readAsBytes();
      if (bytes.length >= _minValidBytes) {
        return bytes;
      }
      await remove(key);
    } catch (e) {
      debugPrint('[DiskCacheBucket] getBytes error: $e');
    }
    return null;
  }

  Future<File> putBytes(String key, Uint8List bytes) async {
    await _ensureReady();
    final dir = await _getDir();
    final targetFile = File('${dir.path}/$key');
    final tempFile =
        File('${dir.path}/$key.${DateTime.now().microsecondsSinceEpoch}.tmp');

    await tempFile.writeAsBytes(bytes, flush: false);
    if (await targetFile.exists()) {
      try {
        await targetFile.delete();
      } catch (_) {}
    }
    final result = await tempFile.rename(targetFile.path);

    _touchLru(key, bytes.length);

    if (_totalBytes > maxBytes) {
      _evictExcessInBackground(dir.path);
    }

    return result;
  }

  void _evictExcessInBackground(String dirPath) {
    final targetBytes = (maxBytes * 0.8).toInt();
    final pathsToDelete = <String>[];

    while (_totalBytes > targetBytes && _index.isNotEmpty) {
      final oldestKey = _index.keys.first;
      final size = _index.remove(oldestKey) ?? 0;
      _totalBytes = (_totalBytes - size).clamp(0, 1 << 60);
      pathsToDelete.add('$dirPath/$oldestKey');
    }

    if (pathsToDelete.isNotEmpty) {
      _scheduleManifestSave();
      unawaited(Isolate.run(() {
        for (final path in pathsToDelete) {
          try {
            final f = File(path);
            if (f.existsSync()) f.deleteSync();
          } catch (_) {}
        }
      }));
    }
  }

  Future<void> remove(String key) async {
    await _ensureReady();
    final removedSize = _index.remove(key);
    if (removedSize != null) {
      _totalBytes = (_totalBytes - removedSize).clamp(0, 1 << 60);
      _scheduleManifestSave();
    }

    final dir = await _getDir();
    final file = File('${dir.path}/$key');
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  Future<void> clear() async {
    _manifestSaveTimer?.cancel();
    _manifestSaveTimer = null;
    _manifestDirty = false;
    _index.clear();
    _totalBytes = 0;
    _initFuture = null;
    _manifestHealthy = false;

    final dir = await _getDir();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    _dir = null;
  }
}
