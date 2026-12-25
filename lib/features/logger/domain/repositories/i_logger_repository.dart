import 'package:mekuru/features/logger/domain/models/log_entry.dart';

abstract class ILoggerRepository {
  Future<void> log(SystemLogEntry entry);
  Future<List<SystemLogEntry>> getLogs();
  Future<void> clearLogs();
  Future<void> deleteLog(String id);
  Stream<void> watchLogs();
}
