import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// 檔案式 API 日誌持久化與容量留存引擎（對齊 EquityTracker `LogFileStorage`）。
class ApiLogFileStorage {
  static const String subDirApi = 'api';

  final Directory? _overrideBaseDir;
  final int maxFiles;
  final Random _random;

  ApiLogFileStorage({
    Directory? baseDir,
    this.maxFiles = 100,
    Random? random,
  })  : _overrideBaseDir = baseDir,
        _random = random ?? Random();

  /// 取得 API 日誌目錄（`.runtime/log/api` 或測試覆寫目錄）。
  Future<Directory> getLogDirectory() async {
    final Directory dir;
    if (_overrideBaseDir != null) {
      dir = Directory('${_overrideBaseDir.path}/$subDirApi');
    } else {
      final appDir = await getApplicationDocumentsDirectory();
      dir = Directory('${appDir.path}/.runtime/log/$subDirApi');
    }
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// 產生排序友善檔名：`yyyyMMdd_HHmmss_<category>_<action>_<random6>.json`
  String generateFileName({
    required String category,
    required String actionType,
    DateTime? now,
  }) {
    final dt = (now ?? DateTime.now()).toLocal();
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    final random = _random.nextInt(999999).toString().padLeft(6, '0');

    final safeCategory = _sanitizeSegment(category, fallback: 'other');
    final safeAction = _sanitizeSegment(actionType, fallback: 'Other');
    return '$y$m${d}_$h$min${s}_${safeCategory}_${safeAction}_$random.json';
  }

  String _sanitizeSegment(String input, {required String fallback}) {
    final cleaned = input.replaceAll(RegExp(r'[^a-zA-Z0-9-]'), '');
    return cleaned.isEmpty ? fallback : cleaned;
  }

  /// 寫入單筆 API 日誌 JSON 檔並執行留存上限清理。
  Future<File?> writeLog(
    String fileName,
    Map<String, dynamic> data,
  ) async {
    try {
      final dir = await getLogDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      final jsonString = jsonEncode(data);
      await file.writeAsString(jsonString, mode: FileMode.write, flush: true);

      await enforceRetentionPolicy();
      return file;
    } catch (e) {
      debugPrint('[ApiLogFileStorage] Failed to write log $fileName: $e');
      return null;
    }
  }

  /// 列出全部 API 日誌檔案（依檔名降冪排序，最新在前）。
  Future<List<File>> listLogFiles() async {
    try {
      final dir = await getLogDirectory();
      if (!await dir.exists()) return [];

      final entities = await dir.list().toList();
      final files = entities
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList();
      files.sort((a, b) => b.path.compareTo(a.path));
      return files;
    } catch (e) {
      debugPrint('[ApiLogFileStorage] Failed to list log files: $e');
      return [];
    }
  }

  /// 僅讀取檔案前 [maxBytes] 位元組作為標頭預覽，維持列表低記憶體佔用。
  Future<String> readHeaderPreview(File file, {int maxBytes = 2048}) async {
    try {
      if (!await file.exists()) return '';
      final length = await file.length();
      if (length <= maxBytes) {
        return await file.readAsString();
      }

      final bytes = await file.openRead(0, maxBytes).expand((c) => c).toList();
      return utf8.decode(bytes, allowMalformed: true);
    } catch (_) {
      return '';
    }
  }

  Future<bool> deleteLog(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('[ApiLogFileStorage] Failed to delete log ${file.path}: $e');
      return false;
    }
  }

  Future<void> clearLogs() async {
    try {
      final dir = await getLogDirectory();
      if (!await dir.exists()) return;
      final entities = await dir.list().toList();
      for (final entity in entities) {
        if (entity is File) {
          await entity.delete();
        }
      }
    } catch (e) {
      debugPrint('[ApiLogFileStorage] Failed to clear logs: $e');
    }
  }

  Future<void> enforceRetentionPolicy() async {
    try {
      final files = await listLogFiles();
      if (files.length <= maxFiles) return;
      final toDelete = files.sublist(maxFiles);
      for (final file in toDelete) {
        await deleteLog(file);
      }
    } catch (e) {
      debugPrint('[ApiLogFileStorage] Failed to enforce retention policy: $e');
    }
  }
}
