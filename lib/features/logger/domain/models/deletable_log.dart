import 'dart:io';

/// 支援列表拖曳至底部垃圾桶刪除的檔案型日誌共用契約。
abstract class DeletableLog {
  String get id;
  File get file;
  DateTime get timestamp;
}
