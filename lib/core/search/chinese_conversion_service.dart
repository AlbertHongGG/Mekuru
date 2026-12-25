import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/search/opencc_conversion_engine.dart';

/// 繁簡中文偵測與轉換服務介面。
abstract class IChineseConversionService {
  /// 檢查字串是否包含漢字（涵蓋 CJK 基本區完整範圍與擴展區 A）。
  bool containsChinese(String text);

  /// 轉換為繁體中文（發生引擎異常時安全降級回原字串）。
  Future<String> toTraditional(String text);

  /// 轉換為簡體中文（發生引擎異常時安全降級回原字串）。
  Future<String> toSimplified(String text);
}

/// 具 LRU 快取與引擎容錯降級保護的繁簡轉換服務。
class ChineseConversionService implements IChineseConversionService {
  static final RegExp _cjkPattern = RegExp(r'[\u3400-\u4DBF\u4E00-\u9FFF]');

  final IChineseConversionEngine _engine;
  final int maxCacheEntries;
  final Map<ChineseConversionMode, LinkedHashMap<String, String>> _caches = {};

  ChineseConversionService({
    IChineseConversionEngine? engine,
    this.maxCacheEntries = 128,
  }) : _engine = engine ?? OpenCCConversionEngine();

  @override
  bool containsChinese(String text) => _cjkPattern.hasMatch(text);

  @override
  Future<String> toTraditional(String text) {
    return _convert(text, ChineseConversionMode.s2t);
  }

  @override
  Future<String> toSimplified(String text) {
    return _convert(text, ChineseConversionMode.t2s);
  }

  /// 釋放底層轉換引擎的原生資源。
  void dispose() {
    _engine.dispose();
  }

  Future<String> _convert(String text, ChineseConversionMode mode) async {
    if (text.isEmpty || !containsChinese(text)) return text;

    final cache = _caches.putIfAbsent(mode, LinkedHashMap<String, String>.new);
    final cached = _getFromCache(cache, text);
    if (cached != null) return cached;

    try {
      final converted = await _engine.convert(text, mode);
      _putInCache(cache, text, converted);
      return converted;
    } catch (e) {
      debugPrint(
        '[ChineseConversionService] ${mode.name} failed for "$text": $e',
      );
      return text;
    }
  }

  String? _getFromCache(LinkedHashMap<String, String> cache, String key) {
    final value = cache.remove(key);
    if (value != null) {
      cache[key] = value;
    }
    return value;
  }

  void _putInCache(
    LinkedHashMap<String, String> cache,
    String key,
    String value,
  ) {
    if (maxCacheEntries <= 0) return;
    cache.remove(key);
    cache[key] = value;
    while (cache.length > maxCacheEntries) {
      cache.remove(cache.keys.first);
    }
  }
}

final chineseConversionServiceProvider =
    Provider<IChineseConversionService>((ref) {
  final service = ChineseConversionService();
  ref.onDispose(service.dispose);
  return service;
});
