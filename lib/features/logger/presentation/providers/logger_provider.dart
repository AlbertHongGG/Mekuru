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

class SystemLogsNotifier extends StateNotifier<AsyncValue<List<SystemLogEntry>>> {
  final ILoggerRepository repository;
  StreamSubscription<void>? _subscription;

  SystemLogsNotifier(this.repository) : super(const AsyncValue.loading()) {
    loadLogs();
    _subscription = repository.watchLogs().listen((_) {
      loadLogs();
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> loadLogs() async {
    try {
      final logs = await repository.getLogs();
      state = AsyncValue.data(logs);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> clearLogs() async {
    await repository.clearLogs();
    await loadLogs();
  }

  Future<void> removeLog(String id) async {
    await repository.deleteLog(id);
    await loadLogs();
  }
}

final systemLogsProvider =
    StateNotifierProvider<SystemLogsNotifier, AsyncValue<List<SystemLogEntry>>>(
  (ref) => SystemLogsNotifier(ref.watch(loggerRepositoryProvider)),
);
