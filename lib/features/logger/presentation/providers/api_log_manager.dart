import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/features/logger/data/sources/api_log_file_storage.dart';
import 'package:mekuru/features/logger/domain/models/api_log_category.dart';
import 'package:mekuru/features/logger/domain/models/api_log_entry.dart';
import 'package:mekuru/features/logger/domain/models/api_log_record.dart';
import 'package:mekuru/features/logger/domain/services/i_api_logger.dart';
import 'package:mekuru/features/settings/presentation/providers/settings_provider.dart';

final apiLogFileStorageProvider = Provider<ApiLogFileStorage>((ref) {
  return ApiLogFileStorage();
});

/// API 日誌管理器（對齊 EquityTracker `ApiLogManager`）。
///
/// 職責：
/// 1. 內建 `settingsProvider.enableApiLogging` 開關守門（關閉時零磁碟 I/O）。
/// 2. 透過 [ApiLogFileStorage] 持久化每筆完整解密後之 API 互動紀錄。
/// 3. 維護輕量級 [ApiLogEntry] 列表狀態，支援單筆拖曳刪除與依分類清除。
class ApiLogManager extends AsyncNotifier<List<ApiLogEntry>>
    implements IApiLogger {
  late ApiLogFileStorage _storage;

  @override
  Future<List<ApiLogEntry>> build() async {
    _storage = ref.watch(apiLogFileStorageProvider);
    return _loadEntries();
  }

  Future<List<ApiLogEntry>> _loadEntries() async {
    try {
      final files = await _storage.listLogFiles();
      final entries = <ApiLogEntry>[];

      for (final file in files) {
        final preview = await _storage.readHeaderPreview(file, maxBytes: 2048);
        entries.add(ApiLogEntry.fromFileWithHeader(file, preview));
      }

      entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return entries;
    } catch (e) {
      debugPrint('[ApiLogManager] Failed to load entries: $e');
      return [];
    }
  }

  Future<List<ApiLogEntry>> _ensureLoaded() async {
    if (state.hasValue) return state.value!;
    return future;
  }

  @override
  Future<void> logInteraction(ApiLogRecord record) async {
    try {
      final isEnabled = ref.read(settingsProvider).enableApiLogging;
      if (!isEnabled) return;

      final fileName = _storage.generateFileName(
        category: record.category.key,
        actionType: record.actionType,
      );

      final file = await _storage.writeLog(fileName, record.toJson());
      if (file == null) return;

      final newEntry = record.toEntry(file);
      final current = await _ensureLoaded();
      final updated = [
        newEntry,
        ...current.where((e) => e.id != newEntry.id),
      ];
      final trimmed = updated.length > _storage.maxFiles
          ? updated.sublist(0, _storage.maxFiles)
          : updated;
      state = AsyncValue.data(trimmed);
    } catch (e) {
      debugPrint('[ApiLogManager] Failed to log interaction: $e');
    }
  }

  Future<void> reload() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_loadEntries);
  }

  Future<void> deleteLog(ApiLogEntry entry) async {
    await _storage.deleteLog(entry.file);
    final current = await _ensureLoaded();
    state = AsyncValue.data(
      current.where((item) => item.id != entry.id).toList(),
    );
  }

  Future<void> clearLogsByCategory(ApiLogCategory? category) async {
    if (category == null) {
      await clearAllLogs();
      return;
    }

    final current = await _ensureLoaded();
    final toDelete = current.where((item) => item.category == category).toList();
    final remaining =
        current.where((item) => item.category != category).toList();

    for (final entry in toDelete) {
      await _storage.deleteLog(entry.file);
    }
    state = AsyncValue.data(remaining);
  }

  Future<void> clearAllLogs() async {
    await _storage.clearLogs();
    state = const AsyncValue.data([]);
  }
}

final apiLogManagerProvider =
    AsyncNotifierProvider<ApiLogManager, List<ApiLogEntry>>(
  ApiLogManager.new,
);

final apiLoggerProvider = Provider<IApiLogger>((ref) {
  return ref.read(apiLogManagerProvider.notifier);
});

final filteredApiLogsProvider =
    Provider.family<List<ApiLogEntry>, ApiLogCategory?>((ref, category) {
  final logs = ref.watch(apiLogManagerProvider).valueOrNull ?? const [];
  if (category == null) return logs;
  return logs.where((entry) => entry.category == category).toList();
});
