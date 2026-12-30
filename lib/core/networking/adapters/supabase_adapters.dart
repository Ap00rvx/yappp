import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../supabase/supabase_gateway.dart';
import '../request_manager/request_adapter.dart';
import '../request_manager/request_cancel_token.dart';
import '../request_manager/request_models.dart';
import '../request_manager/request_result.dart';

/// Operation-specific adapter routing Supabase Database calls through
/// [RequestManager].
final class SupabaseDbAdapter {
  const SupabaseDbAdapter({
    required SupabaseGateway gateway,
    required RequestManager requestManager,
  }) : _gateway = gateway,
       _requestManager = requestManager;

  final SupabaseGateway _gateway;
  final RequestManager _requestManager;

  Future<RequestResult<T>> run<T>({
    required RequestMetadata metadata,
    required Future<T> Function(SupabaseClient client) operation,
    RequestConfig config = const RequestConfig(),
    RequestCancelToken? cancelToken,
  }) {
    return _requestManager.execute<T>(
      metadata: RequestMetadata(
        operationName: metadata.operationName,
        operationType: RequestOperationType.supabaseDb,
        dedupeKey: metadata.dedupeKey,
        idempotencyKey: metadata.idempotencyKey,
        featureTag: metadata.featureTag,
        isMutation: metadata.isMutation,
        persistWhenOffline: metadata.persistWhenOffline,
        allowAuthRefresh: metadata.allowAuthRefresh,
        tags: metadata.tags,
      ),
      config: config,
      cancelToken: cancelToken,
      task: (_) => operation(_gateway.client),
    );
  }
}

/// Operation-specific adapter routing Supabase Auth calls through
/// [RequestManager] at `critical` priority by default.
final class SupabaseAuthAdapter {
  const SupabaseAuthAdapter({
    required SupabaseGateway gateway,
    required RequestManager requestManager,
  }) : _gateway = gateway,
       _requestManager = requestManager;

  final SupabaseGateway _gateway;
  final RequestManager _requestManager;

  Future<RequestResult<T>> run<T>({
    required String operationName,
    required Future<T> Function(GoTrueClient auth) operation,
    RequestCancelToken? cancelToken,
  }) {
    return _requestManager.execute<T>(
      metadata: RequestMetadata(
        operationName: operationName,
        operationType: RequestOperationType.supabaseAuth,
        featureTag: 'auth',
        allowAuthRefresh: false,
      ),
      config: const RequestConfig(
        priority: RequestPriority.critical,
        retry: RetryConfig.none(),
      ),
      cancelToken: cancelToken,
      task: (_) => operation(_gateway.client.auth),
    );
  }
}

/// Operation-specific adapter routing Supabase Storage calls through
/// [RequestManager].
final class SupabaseStorageAdapter {
  const SupabaseStorageAdapter({
    required SupabaseGateway gateway,
    required RequestManager requestManager,
  }) : _gateway = gateway,
       _requestManager = requestManager;

  final SupabaseGateway _gateway;
  final RequestManager _requestManager;

  Future<RequestResult<String>> uploadBytes({
    required String bucket,
    required String path,
    required Uint8List bytes,
    String? contentType,
    bool upsert = false,
    RequestCancelToken? cancelToken,
  }) {
    return _requestManager.execute<String>(
      metadata: RequestMetadata(
        operationName: 'storage.upload.$bucket',
        operationType: RequestOperationType.supabaseStorage,
        idempotencyKey: '$bucket/$path',
        featureTag: 'media',
        isMutation: true,
      ),
      config: const RequestConfig(
        priority: RequestPriority.high,
        timeout: Duration(seconds: 60),
      ),
      cancelToken: cancelToken,
      task: (_) => _gateway.client.storage
          .from(bucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: contentType, upsert: upsert),
          ),
    );
  }

  Future<RequestResult<String>> createSignedUrl({
    required String bucket,
    required String path,
    int expiresInSeconds = 3600,
    RequestCancelToken? cancelToken,
  }) {
    return _requestManager.execute<String>(
      metadata: RequestMetadata(
        operationName: 'storage.signedUrl.$bucket',
        operationType: RequestOperationType.supabaseStorage,
        dedupeKey: 'signedUrl:$bucket:$path',
        featureTag: 'media',
      ),
      config: const RequestConfig(coalesceInFlight: true),
      cancelToken: cancelToken,
      task: (_) => _gateway.client.storage
          .from(bucket)
          .createSignedUrl(path, expiresInSeconds),
    );
  }

  /// Resolves a public URL for a public bucket (`avatars`, `post-media`).
  String getPublicUrl({required String bucket, required String path}) =>
      _gateway.client.storage.from(bucket).getPublicUrl(path);
}

/// Operation-specific adapter routing Supabase Edge Functions through
/// [RequestManager].
final class SupabaseEdgeAdapter {
  const SupabaseEdgeAdapter({
    required SupabaseGateway gateway,
    required RequestManager requestManager,
  }) : _gateway = gateway,
       _requestManager = requestManager;

  final SupabaseGateway _gateway;
  final RequestManager _requestManager;

  Future<RequestResult<FunctionResponse>> invoke({
    required String functionName,
    Map<String, Object?>? body,
    RequestConfig config = const RequestConfig(),
    RequestCancelToken? cancelToken,
  }) {
    return _requestManager.execute<FunctionResponse>(
      metadata: RequestMetadata(
        operationName: 'edge.$functionName',
        operationType: RequestOperationType.supabaseEdgeFunction,
        isMutation: true,
      ),
      config: config,
      cancelToken: cancelToken,
      task: (_) => _gateway.client.functions.invoke(functionName, body: body),
    );
  }
}
