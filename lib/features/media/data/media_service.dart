import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/networking/adapters/supabase_adapters.dart';
import '../../../core/networking/request_manager/request_result.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/utils/id_generator.dart';

/// Selected local image bytes ready for preview and upload.
final class PickedMedia {
  const PickedMedia({
    required this.bytes,
    required this.extension,
    required this.contentType,
  });

  final Uint8List bytes;
  final String extension;
  final String contentType;
}

/// Handles picking images and uploading them through [SupabaseStorageAdapter]
/// (which routes all uploads through `RequestManager`).
final class MediaService {
  MediaService({
    required SupabaseStorageAdapter storageAdapter,
    required IdGenerator idGenerator,
    ImagePicker? picker,
  }) : _storageAdapter = storageAdapter,
       _idGenerator = idGenerator,
       _picker = picker ?? ImagePicker();

  final SupabaseStorageAdapter _storageAdapter;
  final IdGenerator _idGenerator;
  final ImagePicker _picker;

  Future<PickedMedia?> pickImage({
    ImageSource source = ImageSource.gallery,
    double maxWidth = 1440,
    int imageQuality = 82,
  }) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: maxWidth,
      imageQuality: imageQuality,
    );
    if (file == null) return null;

    final bytes = await file.readAsBytes();
    final lower = file.name.toLowerCase();
    final (ext, contentType) = lower.endsWith('.png')
        ? ('png', 'image/png')
        : (lower.endsWith('.webp')
              ? ('webp', 'image/webp')
              : ('jpg', 'image/jpeg'));

    return PickedMedia(bytes: bytes, extension: ext, contentType: contentType);
  }

  /// Uploads a post image to `post-media/{userId}/{uuid}.{ext}` and returns
  /// its public URL.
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

  /// Uploads a user avatar to `avatars/{userId}/avatar.{ext}` (upsert) and
  /// returns its cache-busted public URL.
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
