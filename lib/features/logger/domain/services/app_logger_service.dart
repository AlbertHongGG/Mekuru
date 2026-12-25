import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/features/logger/domain/models/log_entry.dart';
import 'package:mekuru/features/logger/domain/repositories/i_logger_repository.dart';
import 'package:mekuru/features/logger/presentation/providers/logger_provider.dart';
import 'package:mekuru/features/settings/presentation/providers/settings_provider.dart';
import 'package:uuid/uuid.dart';

/// 系統通知事件日誌服務介面（與檔案式 [IApiLogger] 職責徹底分離）。
abstract class IAppLogger {
  void logSystemEvent(String eventType, Map<String, dynamic> data);
}

class AppLoggerService implements IAppLogger {
  final ILoggerRepository _repository;
  final Ref _ref;

  AppLoggerService(this._repository, this._ref);

  @override
  void logSystemEvent(String eventType, Map<String, dynamic> data) {
    final settings = _ref.read(settingsProvider);
    if (!settings.enableSystemLogging) {
      return;
    }

    final entry = SystemLogEntry(
      id: const Uuid().v4(),
      timestamp: DateTime.now(),
      eventType: eventType,
      data: data,
    );

    _repository.log(entry);
  }
}

final appLoggerProvider = Provider<IAppLogger>((ref) {
  return AppLoggerService(
    ref.watch(loggerRepositoryProvider),
    ref,
  );
});
