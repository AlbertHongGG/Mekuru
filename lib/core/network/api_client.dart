import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/network/interceptors/api_log_interceptor.dart';
import 'package:mekuru/features/logger/domain/services/i_api_logger.dart';
import 'package:mekuru/features/logger/presentation/providers/api_log_manager.dart';
import 'package:mekuru/features/settings/presentation/providers/settings_provider.dart';

class ApiClient {
  late final Dio _dio;
  final Ref _ref;
  final ProviderListenable<IApiLogger> _apiLoggerProvider;

  ApiClient(
    String baseUrl,
    this._ref,
    this._apiLoggerProvider, {
    Dio? dioOverride,
  }) {
    _dio = dioOverride ??
        Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 30),
            receiveTimeout: const Duration(seconds: 30),
          ),
        );

    if (dioOverride == null) {
      _dio.interceptors.add(ApiLogInterceptor(_ref, _apiLoggerProvider));
    }
  }

  Dio get dio => _dio;

  /// 建立漫畫來源專用 [Dio]，結構性保證攔截器執行順序：
  /// 1. [interceptorBuilder] 建立的來源攔截器（簽章／認證／解密）永遠先執行；
  /// 2. [ApiLogInterceptor] 永遠最後執行，以記錄最終請求與已解密之回應 JSON。
  Dio createProviderDio(
    String baseUrl, {
    required String providerId,
    List<Interceptor> Function(Dio dio)? interceptorBuilder,
  }) {
    final newDio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );
    if (interceptorBuilder != null) {
      newDio.interceptors.addAll(interceptorBuilder(newDio));
    }
    newDio.interceptors.add(
      ApiLogInterceptor(_ref, _apiLoggerProvider, providerId: providerId),
    );
    return newDio;
  }

  /// 建立專用於下載二進位漫畫圖片的 Dio 實例（不掛載 ApiLogInterceptor 以免阻塞主執行緒）。
  Dio createImageDio({
    Duration connectTimeout = const Duration(seconds: 15),
    Duration receiveTimeout = const Duration(seconds: 20),
  }) {
    return Dio(
      BaseOptions(
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
      ),
    );
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  ref.watch(settingsProvider);
  return ApiClient(
    '',
    ref,
    apiLoggerProvider,
  );
});

final dioProvider = Provider<Dio>((ref) {
  return ref.watch(apiClientProvider).dio;
});
