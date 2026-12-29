import 'package:dio/dio.dart';

import '../../errors/app_failure.dart';
import '../../errors/error_mapper.dart';
import '../request_manager/request_cancel_token.dart';

/// Thin Dio adapter for non-Supabase external REST APIs.
///
/// Maps `DioException` into [AppFailure] (including `Retry-After` parsing) and
/// links [RequestCancelToken] to Dio's [CancelToken].
final class RestHttpAdapter {
  RestHttpAdapter({
    required Dio dio,
    ErrorMapper errorMapper = const ErrorMapper(),
  }) : _dio = dio,
       _errorMapper = errorMapper;

  final Dio _dio;
  final ErrorMapper _errorMapper;

  Future<Response<T>> request<T>({
    required String path,
    String method = 'GET',
    Map<String, Object?>? queryParameters,
    Object? data,
    Map<String, String>? headers,
    RequestCancelToken? cancelToken,
  }) async {
    final dioCancelToken = CancelToken();
    cancelToken?.onCancel(() {
      if (!dioCancelToken.isCancelled) {
        dioCancelToken.cancel(cancelToken.reason);
      }
    });

    try {
      return await _dio.request<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: dioCancelToken,
        options: Options(method: method, headers: headers),
      );
    } on DioException catch (error) {
      throw _mapDioException(error);
    }
  }

  AppFailure _mapDioException(DioException error) {
    final statusCode = error.response?.statusCode;
    final retryAfter = _parseRetryAfter(
      error.response?.headers.value('retry-after'),
    );

    if (statusCode != null) {
      return _errorMapper.mapStatusCode(
        statusCode,
        message: error.message,
        retryAfter: retryAfter,
        cause: error,
      );
    }

    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => NetworkFailure(
        kind: NetworkFailureKind.timeout,
        message: error.message ?? 'Request timed out.',
        code: 'dio_timeout',
        cause: error,
      ),
      DioExceptionType.connectionError => NetworkFailure(
        kind: NetworkFailureKind.serverUnreachable,
        message: error.message ?? 'Unable to reach host.',
        code: 'dio_connection_error',
        cause: error,
      ),
      _ => _errorMapper.map(error),
    };
  }

  Duration? _parseRetryAfter(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final seconds = int.tryParse(raw.trim());
    if (seconds != null && seconds >= 0) {
      return Duration(seconds: seconds);
    }
    return null;
  }
}
