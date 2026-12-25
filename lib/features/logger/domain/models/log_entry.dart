import 'package:flutter/foundation.dart';

/// 系統通知事件日誌模型（保存於 Hive `box_system_logs`）。
@immutable
class SystemLogEntry {
  final String id;
  final DateTime timestamp;
  final String eventType;
  final dynamic data;

  const SystemLogEntry({
    required this.id,
    required this.timestamp,
    required this.eventType,
    required this.data,
  });
}
