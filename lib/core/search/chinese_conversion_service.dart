import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:flutter_open_chinese_convert/flutter_open_chinese_convert.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef TextConvertCallback = Future<String> Function(String text);

/// 繁簡中文偵測與轉換服務介面。
abstract class IChineseConversionService {
  /// 檢查字串是否包含漢字（涵蓋 CJK 基本區完整範圍與擴展區 A）。
  bool containsChinese(String text);

  /// 轉換為繁體中文（發生平台或轉換異常時安全降級回原字串）。
  Future<String> toTraditional(String text);

  /// 轉換為簡體中文（發生平台或轉換異常時安全降級回原字串）。
  Future<String> toSimplified(String text);
}

/// 具 LRU 快取與平台容錯降級保護的繁簡轉換服務。
class ChineseConversionService implements IChineseConversionService {
  static final RegExp _cjkPattern = RegExp(r'[\u3400-\u4DBF\u4E00-\u9FFF]');

  final TextConvertCallback _s2tConverter;
  final TextConvertCallback _t2sConverter;
  final int maxCacheEntries;

  final LinkedHashMap<String, String> _tradCache = LinkedHashMap();
  final LinkedHashMap<String, String> _simpCache = LinkedHashMap();

  ChineseConversionService({
    TextConvertCallback? s2tConverter,
    TextConvertCallback? t2sConverter,
    this.maxCacheEntries = 128,
  })  : _s2tConverter = s2tConverter ?? _defaultS2T,
        _t2sConverter = t2sConverter ?? _defaultT2S;

  static Future<String> _defaultS2T(String text) {
    return ChineseConverter.convert(text, S2T());
  }

  static Future<String> _defaultT2S(String text) {
    return ChineseConverter.convert(text, T2S());
  }

  @override
  bool containsChinese(String text) => _cjkPattern.hasMatch(text);

  @override
  Future<String> toTraditional(String text) async {
    if (text.isEmpty || !containsChinese(text)) return text;

    final cached = _getFromCache(_tradCache, text);
    if (cached != null) return cached;

    try {
      final converted = await _s2tConverter(text);
      _putInCache(_tradCache, text, converted);
      return converted;
    } catch (e) {
      debugPrint(
          '[ChineseConversionService] toTraditional failed for "$text": $e');
      return text;
    }
  }

  @override
  Future<String> toSimplified(String text) async {
    if (text.isEmpty || !containsChinese(text)) return text;

    final cached = _getFromCache(_simpCache, text);
    if (cached != null) return cached;

    try {
      final converted = await _t2sConverter(text);
      _putInCache(_simpCache, text, converted);
      return converted;
    } catch (e) {
      debugPrint(
          '[ChineseConversionService] toSimplified failed for "$text": $e');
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
  return ChineseConversionService();
});
