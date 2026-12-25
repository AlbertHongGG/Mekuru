import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/features/logger/data/repositories/logger_repository_impl.dart';
import 'package:mekuru/features/logger/domain/models/log_entry.dart';
import 'package:mekuru/features/logger/domain/repositories/i_logger_repository.dart';

final loggerRepositoryProvider = Provider<ILoggerRepository>((ref) {
  return LoggerRepositoryImpl(
    systemBox: ref.watch(systemLogsBoxProvider),
  );
});

class SystemLogsNotifier extends AsyncNotifier<List<SystemLogEntry>> {
  @override
  Future<List<SystemLogEntry>> build() async {
    final repository = ref.watch(loggerRepositoryProvider);
    final subscription = repository.watchLogs().listen((_) {
      loadLogs();
    });
    ref.onDispose(subscription.cancel);
    return repository.getLogs();
  }

  Future<void> loadLogs() async {
    final repository = ref.read(loggerRepositoryProvider);
    try {
      final logs = await repository.getLogs();
      if (!ref.mounted) return;
      state = AsyncValue.data(logs);
    } catch (e, st) {
      if (!ref.mounted) return;
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> clearLogs() async {
    await ref.read(loggerRepositoryProvider).clearLogs();
    await loadLogs();
  }

  Future<void> removeLog(String id) async {
    await ref.read(loggerRepositoryProvider).deleteLog(id);
    await loadLogs();
  }
}

final systemLogsProvider =
    AsyncNotifierProvider<SystemLogsNotifier, List<SystemLogEntry>>(
  SystemLogsNotifier.new,
);
