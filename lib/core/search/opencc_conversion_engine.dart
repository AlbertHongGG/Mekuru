import 'package:flutter/foundation.dart';
import 'package:flutter_opencc_plus/flutter_opencc_plus.dart';

/// 支援的繁簡中文轉換模式。
enum ChineseConversionMode {
  /// 簡體中文轉繁體中文（OpenCC `s2t`）。
  s2t,

  /// 繁體中文轉簡體中文（OpenCC `t2s`）。
  t2s,
}

/// 繁簡轉換底層引擎抽象。
///
/// 將第三方 OpenCC 套件與應用服務層解耦，便於替換與純單元測試。
abstract interface class IChineseConversionEngine {
  /// 使用指定 [mode] 轉換 [text]。
  Future<String> convert(String text, ChineseConversionMode mode);

  /// 釋放底層原生資源（必須具冪等性）。
  void dispose();
}

/// 單一轉換器句柄抽象，供 [OpenCCConversionEngine] 管理原生資源生命週期。
typedef OpenCCConverterHandle = ({
  String Function(String text) convert,
  void Function() dispose,
});

/// 建立 [OpenCCConverterHandle] 的工廠函式簽章。
typedef OpenCCConverterFactory = Future<OpenCCConverterHandle> Function(
  ChineseConversionMode mode,
);

/// 基於 `flutter_opencc_plus` 的繁簡轉換引擎實作。
///
/// 全專案唯一直接依賴 `flutter_opencc_plus` 的類別，負責：
/// 1. 懶載入：首次需要某模式時才建立 `ZhConverter` 並快取重用。
/// 2. 併發初始化去重：相同模式同時呼叫時共用同一個初始化 Future。
/// 3. 失敗自癒：初始化失敗時移除紀錄，避免單次異常永久污染引擎狀態。
/// 4. 生命週期安全：`dispose()` 具冪等性，且若初始化尚未完成，完成後會立即補釋放避免原生記憶體洩漏。
class OpenCCConversionEngine implements IChineseConversionEngine {
  final OpenCCConverterFactory _factory;
  final Map<ChineseConversionMode, Future<OpenCCConverterHandle>>
      _pendingConverters = {};
  final Map<ChineseConversionMode, OpenCCConverterHandle> _activeConverters =
      {};
  bool _isDisposed = false;

  OpenCCConversionEngine({
    @visibleForTesting OpenCCConverterFactory? converterFactory,
  }) : _factory = converterFactory ?? _defaultConverterFactory;

  static OpenCCConfig _configFor(ChineseConversionMode mode) {
    return switch (mode) {
      ChineseConversionMode.s2t => OpenCCConfig.s2t,
      ChineseConversionMode.t2s => OpenCCConfig.t2s,
    };
  }

  static Future<OpenCCConverterHandle> _defaultConverterFactory(
    ChineseConversionMode mode,
  ) async {
    final converter = await ZhConverter.create(_configFor(mode));
    return (
      convert: converter.convert,
      dispose: converter.dispose,
    );
  }

  @override
  Future<String> convert(String text, ChineseConversionMode mode) async {
    if (_isDisposed) {
      throw StateError('OpenCCConversionEngine has been disposed.');
    }

    final converterFuture = _pendingConverters.putIfAbsent(
      mode,
      () => _createAndTrack(mode),
    );
    final handle = await converterFuture;

    if (_isDisposed) {
      throw StateError('OpenCCConversionEngine has been disposed.');
    }

    return handle.convert(text);
  }

  Future<OpenCCConverterHandle> _createAndTrack(
    ChineseConversionMode mode,
  ) async {
    try {
      final handle = await _factory(mode);
      if (_isDisposed) {
        // 初始化期間引擎已被釋放：立即釋放剛建立的原生句柄避免洩漏。
        handle.dispose();
        throw StateError('OpenCCConversionEngine has been disposed.');
      }
      _activeConverters[mode] = handle;
      return handle;
    } catch (_) {
      if (!_isDisposed) {
        _pendingConverters.remove(mode);
      }
      rethrow;
    }
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;

    for (final handle in _activeConverters.values) {
      handle.dispose();
    }
    _activeConverters.clear();
    _pendingConverters.clear();
  }
}
