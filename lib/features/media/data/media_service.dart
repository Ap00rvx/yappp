import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/networking/adapters/supabase_adapters.dart';
import '../../../core/networking/request_manager/request_result.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/utils/id_generator.dart';

/// Instagram-style compression presets applied before upload.
enum MediaUploadProfile {
  /// Feed posts & chat photos: crisp on mobile screens, fast upload.
  post(maxDimension: 1080, quality: 78),

  /// Profile avatars: compact square-friendly thumbnail.
  avatar(maxDimension: 400, quality: 75);

  const MediaUploadProfile({required this.maxDimension, required this.quality});

  final int maxDimension;
  final int quality;
}

/// Selected & compressed local image bytes ready for preview and upload.
final class PickedMedia {
  const PickedMedia({
    required this.bytes,
    required this.extension,
    required this.contentType,
    required this.originalBytes,
  });

  final Uint8List bytes;
  final String extension;
  final String contentType;
  final int originalBytes;
}

/// Handles picking, Instagram-style compressing (EXIF-stripped JPEG), and
/// uploading images through [SupabaseStorageAdapter] / `RequestManager`.
final class MediaService {
  MediaService({
    required SupabaseStorageAdapter storageAdapter,
    required IdGenerator idGenerator,
    AppLogger? logger,
    ImagePicker? picker,
  }) : _storageAdapter = storageAdapter,
       _idGenerator = idGenerator,
       _logger = logger,
       _picker = picker ?? ImagePicker();

  final SupabaseStorageAdapter _storageAdapter;
  final IdGenerator _idGenerator;
  final AppLogger? _logger;
  final ImagePicker _picker;

  Future<PickedMedia?> pickImage({
    ImageSource source = ImageSource.gallery,
    MediaUploadProfile profile = MediaUploadProfile.post,
  }) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: profile.maxDimension.toDouble(),
      maxHeight: profile.maxDimension.toDouble(),
    );
    if (file == null) return null;

    final rawBytes = await file.readAsBytes();
    final compressed = await _compressBytes(rawBytes, profile);

    _logger?.info(
      'Compressed image for upload',
      tag: 'media',
      data: {
        'profile': profile.name,
        'originalKb': (rawBytes.length / 1024).round(),
        'compressedKb': (compressed.bytes.length / 1024).round(),
      },
    );

    return compressed;
  }

  Future<PickedMedia> _compressBytes(
    Uint8List rawBytes,
    MediaUploadProfile profile,
  ) async {
    try {
      final result = await FlutterImageCompress.compressWithList(
        rawBytes,
        minWidth: profile.maxDimension,
        minHeight: profile.maxDimension,
        quality: profile.quality,
      );
      if (result.isNotEmpty) {
        return PickedMedia(
          bytes: result,
          extension: 'jpg',
          contentType: 'image/jpeg',
          originalBytes: rawBytes.length,
        );
      }
    } catch (_) {
      // Fallback cleanly on platforms without native compressor support.
    }

    return PickedMedia(
      bytes: rawBytes,
      extension: 'jpg',
      contentType: 'image/jpeg',
      originalBytes: rawBytes.length,
    );
  }

  /// Uploads a compressed post image to `post-media/{userId}/{uuid}.jpg`.
  Future<RequestResult<String>> uploadPostImage({
    required String userId,
    required PickedMedia media,
  }) async {
    final path = '$userId/${_idGenerator.nextId()}.${media.extension}';
    final uploadResult = await _storageAdapter.uploadBytes(
      bucket: SupabaseBuckets.postMedia,
      path: path,
      bytes: media.bytes,
      contentType: media.contentType,
    );
    return switch (uploadResult) {
      RequestSuccess(:final requestId, :final duration, :final attempts) =>
        RequestSuccess<String>(
          data: _storageAdapter.getPublicUrl(
            bucket: SupabaseBuckets.postMedia,
            path: path,
          ),
          requestId: requestId,
          duration: duration,
          attempts: attempts,
        ),
      RequestFailure(:final failure, :final requestId, :final duration) =>
        RequestFailure<String>(
          failure: failure,
          requestId: requestId,
          duration: duration,
        ),
      RequestCancelled(:final requestId, :final duration, :final reason) =>
        RequestCancelled<String>(
          requestId: requestId,
          duration: duration,
          reason: reason,
        ),
    };
  }

  /// Uploads a compressed chat photo to private `chat-media/{convId}/{msgId}.jpg`
  /// and returns its storage path.
  Future<RequestResult<String>> uploadChatImage({
    required String conversationId,
    required String clientMessageId,
    required PickedMedia media,
  }) async {
    final path = '$conversationId/$clientMessageId.${media.extension}';
    final uploadResult = await _storageAdapter.uploadBytes(
      bucket: SupabaseBuckets.chatMedia,
      path: path,
      bytes: media.bytes,
      contentType: media.contentType,
      upsert: true,
    );
    return switch (uploadResult) {
      RequestSuccess(:final requestId, :final duration, :final attempts) =>
        RequestSuccess<String>(
          data: path,
          requestId: requestId,
          duration: duration,
          attempts: attempts,
        ),
      RequestFailure(:final failure, :final requestId, :final duration) =>
        RequestFailure<String>(
          failure: failure,
          requestId: requestId,
          duration: duration,
        ),
      RequestCancelled(:final requestId, :final duration, :final reason) =>
        RequestCancelled<String>(
          requestId: requestId,
          duration: duration,
          reason: reason,
        ),
    };
  }

  /// Resolves a short-lived signed URL for private `chat-media` objects.
  Future<RequestResult<String>> getChatMediaUrl(String storagePath) =>
      _storageAdapter.createSignedUrl(
        bucket: SupabaseBuckets.chatMedia,
        path: storagePath,
      );

  /// Uploads a compressed avatar to `avatars/{userId}/avatar.jpg` (upsert).
  Future<RequestResult<String>> uploadAvatar({
    required String userId,
    required PickedMedia media,
  }) async {
    final path = '$userId/avatar.${media.extension}';
    final uploadResult = await _storageAdapter.uploadBytes(
      bucket: SupabaseBuckets.avatars,
      path: path,
      bytes: media.bytes,
      contentType: media.contentType,
      upsert: true,
    );
    return switch (uploadResult) {
      RequestSuccess(:final requestId, :final duration, :final attempts) =>
        RequestSuccess<String>(
          data:
              '${_storageAdapter.getPublicUrl(bucket: SupabaseBuckets.avatars, path: path)}?t=${DateTime.now().millisecondsSinceEpoch}',
          requestId: requestId,
          duration: duration,
          attempts: attempts,
        ),
      RequestFailure(:final failure, :final requestId, :final duration) =>
        RequestFailure<String>(
          failure: failure,
          requestId: requestId,
          duration: duration,
        ),
      RequestCancelled(:final requestId, :final duration, :final reason) =>
        RequestCancelled<String>(
          requestId: requestId,
          duration: duration,
          reason: reason,
        ),
    };
  }
}

/// Safe fallback when Supabase isn't initialized in isolated widget tests.
final class UnavailableMediaService {
  const UnavailableMediaService();
  AppFailure get unavailableFailure => const StorageFailure(
    kind: StorageFailureKind.uploadFailed,
    message: 'Media service unavailable.',
  );
}
