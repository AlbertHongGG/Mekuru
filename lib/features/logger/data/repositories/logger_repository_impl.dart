import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/features/logger/domain/models/log_entry.dart';
import 'package:mekuru/features/logger/domain/repositories/i_logger_repository.dart';

class LoggerRepositoryImpl implements ILoggerRepository {
  final ILocalStorage<SystemLogEntry> systemBox;
  final int maxLogs = 200;

  LoggerRepositoryImpl({required this.systemBox});

  @override
  Future<void> log(SystemLogEntry entry) async {
    await systemBox.put(entry.id, entry);
    await _enforceRetentionPolicy();
  }

  @override
  Future<List<SystemLogEntry>> getLogs() async {
    final logs = systemBox.getAll().toList();
    logs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return logs;
  }

  @override
  Future<void> clearLogs() async {
    await systemBox.clear();
  }

  @override
  Future<void> deleteLog(String id) async {
    await systemBox.delete(id);
  }

  @override
  Stream<void> watchLogs() => systemBox.watchAll();

  Future<void> _enforceRetentionPolicy() async {
    final allValues = systemBox.getAll();
    if (allValues.length <= maxLogs) return;

    final logs = allValues.toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final toDeleteCount = logs.length - maxLogs;
    final keysToDelete = logs.take(toDeleteCount).map((e) => e.id).toList();
    await systemBox.deleteAll(keysToDelete);
  }
}
