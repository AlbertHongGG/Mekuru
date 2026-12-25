import 'package:mekuru/features/logger/domain/models/api_log_record.dart';

/// API 互動日誌寫入窄介面，解耦網路攔截器與持久化／狀態管理實作。
abstract class IApiLogger {
  Future<void> logInteraction(ApiLogRecord record);
}
