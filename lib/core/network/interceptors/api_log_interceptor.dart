import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:mekuru/core/network/json_response_parser.dart';
import 'package:mekuru/features/comic/data/sources/base_comic_provider.dart';
import 'package:mekuru/features/logger/domain/models/api_log_category.dart';
import 'package:mekuru/features/logger/domain/models/api_log_record.dart';
import 'package:mekuru/features/logger/domain/services/i_api_logger.dart';

class _ApiLogContext {
  final Stopwatch stopwatch;
  final String startTimeIso;
  final String actionType;
  final ApiLogRequest requestSnapshot;

  _ApiLogContext({
    required this.stopwatch,
    required this.startTimeIso,
    required this.actionType,
    required this.requestSnapshot,
  });
}

/// 結構化 API 互動日誌攔截器。
///
/// 設計不變量（由 [ApiClient.createProviderDio] 結構性強制）：
/// 永遠掛載於 Provider 專屬攔截器（簽章／認證／AES 解密）**之後**：
/// - `onRequest`：捕捉最終已簽章的 URL、Headers、QueryParameters 與 Body 快照。
/// - `onResponse`：捕捉已經解密與結構化的回應 JSON Body。
/// - `onError`：捕捉網路錯誤、HTTP 錯誤與上游攔截器拒絕之解密／驗證失敗。
class ApiLogInterceptor extends Interceptor {
  static const String _contextExtraKey = '_mekuru_api_log_context';

  final Ref _ref;
  final ProviderListenable<IApiLogger> _apiLoggerProvider;
  final String? providerId;

  ApiLogInterceptor(
    this._ref,
    this._apiLoggerProvider, {
    this.providerId,
  });

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final stopwatch = Stopwatch()..start();
    final actionType = options.extra['actionType'] as String? ?? 'Other';

    final requestSnapshot = ApiLogRequest(
      url: options.uri.toString(),
      method: options.method,
      headers: Map<String, dynamic>.from(options.headers),
      queryParameters: options.queryParameters.isNotEmpty
          ? Map<String, dynamic>.from(options.queryParameters)
          : null,
      body: _snapshotRequestBody(options),
    );

    options.extra[_contextExtraKey] = _ApiLogContext(
      stopwatch: stopwatch,
      startTimeIso: DateTime.now().toIso8601String(),
      actionType: actionType,
      requestSnapshot: requestSnapshot,
    );

    super.onRequest(options, handler);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final ctx = _extractContext(response.requestOptions);
    ctx.stopwatch.stop();

    final statusCode = response.statusCode;
    final isError = statusCode != null && (statusCode < 200 || statusCode >= 300);
    final category = ApiLogCategory.fromProviderId(providerId);
    final sourceName = '${category.label} · ${ctx.actionType}';

    final record = ApiLogRecord(
      timestamp: ctx.startTimeIso,
      category: category,
      actionType: ctx.actionType,
      sourceName: sourceName,
      method: ctx.requestSnapshot.method,
      statusCode: statusCode,
      durationMs: ctx.stopwatch.elapsedMilliseconds,
      isError: isError,
      request: ctx.requestSnapshot,
      response: ApiLogResponse(
        statusCode: statusCode,
        headers: Map<String, dynamic>.from(response.headers.map),
        body: _snapshotResponseBody(response),
        error: isError ? 'HTTP $statusCode: ${response.statusMessage ?? ''}' : null,
      ),
    );

    unawaited(_ref.read(_apiLoggerProvider).logInteraction(record));
    super.onResponse(response, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final ctx = _extractContext(err.requestOptions);
    ctx.stopwatch.stop();

    final response = err.response;
    final statusCode = response?.statusCode;
    final category = ApiLogCategory.fromProviderId(providerId);
    final sourceName = '${category.label} · ${ctx.actionType}';

    final isCancelled = err.type == DioExceptionType.cancel;

    final record = ApiLogRecord(
      timestamp: ctx.startTimeIso,
      category: category,
      actionType: ctx.actionType,
      sourceName: sourceName,
      method: ctx.requestSnapshot.method,
      statusCode: statusCode,
      durationMs: ctx.stopwatch.elapsedMilliseconds,
      isError: !isCancelled,
      request: ctx.requestSnapshot,
      response: ApiLogResponse(
        statusCode: statusCode,
        headers: response != null
            ? Map<String, dynamic>.from(response.headers.map)
            : null,
        body: response != null ? _snapshotResponseBody(response) : null,
        error: isCancelled ? '請求已取消' : _formatErrorMessage(err),
      ),
    );

    unawaited(_ref.read(_apiLoggerProvider).logInteraction(record));
    super.onError(err, handler);
  }

  _ApiLogContext _extractContext(RequestOptions options) {
    final existing = options.extra[_contextExtraKey];
    if (existing is _ApiLogContext) return existing;

    final actionType = options.extra['actionType'] as String? ?? 'Other';
    return _ApiLogContext(
      stopwatch: Stopwatch(),
      startTimeIso: DateTime.now().toIso8601String(),
      actionType: actionType,
      requestSnapshot: ApiLogRequest(
        url: options.uri.toString(),
        method: options.method,
        headers: Map<String, dynamic>.from(options.headers),
        queryParameters: options.queryParameters.isNotEmpty
            ? Map<String, dynamic>.from(options.queryParameters)
            : null,
        body: _snapshotRequestBody(options),
      ),
    );
  }

  dynamic _snapshotRequestBody(RequestOptions options) {
    final data = options.data;
    if (data == null) return null;
    if (data is List<int> ||
        options.contentType?.contains('multipart/form-data') == true) {
      return '[Binary Data / Stream]';
    }
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return JsonResponseParser.tryDecodeIfJsonString(data);
  }

  dynamic _snapshotResponseBody(Response response) {
    final options = response.requestOptions;
    final data = response.data;
    if (data == null) return null;
    if (options.responseType == ResponseType.bytes ||
        options.responseType == ResponseType.stream) {
      return '[Binary Data / Stream]';
    }
    if (data is List<int>) {
      return '[Binary Data]';
    }
    return JsonResponseParser.tryDecodeIfJsonString(data);
  }

  String _formatErrorMessage(DioException err) {
    final inner = err.error;
    if (inner is ServerException) return inner.message;
    if (inner is AuthException) return inner.message;
    if (inner != null) return inner.toString();
    if (err.message != null && err.message!.isNotEmpty) return err.message!;
    return err.toString();
  }
}
