import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/networking/adapters/supabase_adapters.dart';
import '../../../core/networking/request_manager/request_result.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/utils/id_generator.dart';

/// Recorded compact AAC voice note ready for preview and upload.
final class RecordedVoiceNote {
  const RecordedVoiceNote({
    required this.bytes,
    required this.durationSeconds,
    required this.path,
  });

  final Uint8List bytes;
  final int durationSeconds;
  final String path;
}

/// Records compact voice notes (64 kbps mono AAC `.m4a`) and uploads them
/// through [SupabaseStorageAdapter] / `RequestManager`.
final class VoiceNoteService {
  VoiceNoteService({
    required SupabaseStorageAdapter storageAdapter,
    required IdGenerator idGenerator,
    AppLogger? logger,
    AudioRecorder? recorder,
  }) : _storageAdapter = storageAdapter,
       _idGenerator = idGenerator,
       _logger = logger,
       _recorder = recorder ?? AudioRecorder();

  final SupabaseStorageAdapter _storageAdapter;
  final IdGenerator _idGenerator;
  final AppLogger? _logger;
  final AudioRecorder _recorder;

  DateTime? _startedAt;
  String? _currentPath;

  Future<bool> hasPermission() => _recorder.hasPermission();

  Future<bool> startRecording() async {
    final permitted = await _recorder.hasPermission();
    if (!permitted) return false;

    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/yappp_voice_${_idGenerator.nextId()}.m4a';
    _currentPath = path;
    _startedAt = DateTime.now().toUtc();

    await _recorder.start(
      const RecordConfig(bitRate: 64000, sampleRate: 24000, numChannels: 1),
      path: path,
    );
    return true;
  }

  Future<RecordedVoiceNote?> stopRecording() async {
    final recordedPath = await _recorder.stop() ?? _currentPath;
    final startedAt = _startedAt;
    _startedAt = null;
    _currentPath = null;

    if (recordedPath == null) return null;
    final file = File(recordedPath);
    if (!file.existsSync()) return null;

    final bytes = await file.readAsBytes();
    final secs = startedAt == null
        ? 1
        : DateTime.now().toUtc().difference(startedAt).inSeconds.clamp(1, 600);

    _logger?.info(
      'Recorded voice note',
      tag: 'voice',
      data: {'durationSec': secs, 'sizeKb': (bytes.length / 1024).round()},
    );

    return RecordedVoiceNote(
      bytes: bytes,
      durationSeconds: secs,
      path: recordedPath,
    );
  }

  Future<void> cancelRecording() async {
    final path = _currentPath;
    _startedAt = null;
    _currentPath = null;
    await _recorder.cancel();
    if (path != null) {
      final file = File(path);
      if (file.existsSync()) {
        await file.delete();
      }
    }
  }

  Future<RequestResult<String>> uploadPostVoiceNote({
    required String userId,
    required RecordedVoiceNote note,
  }) async {
    final storagePath = '$userId/${_idGenerator.nextId()}.m4a';
    final result = await _storageAdapter.uploadBytes(
      bucket: SupabaseBuckets.postMedia,
      path: storagePath,
      bytes: note.bytes,
      contentType: 'audio/mp4',
    );
    return switch (result) {
      RequestSuccess(:final requestId, :final duration, :final attempts) =>
        RequestSuccess<String>(
          data: _storageAdapter.getPublicUrl(
            bucket: SupabaseBuckets.postMedia,
            path: storagePath,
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

  /// Uploads a voice note to private `chat-media/{convId}/{msgId}.m4a` and
  /// returns its storage path.
  Future<RequestResult<String>> uploadChatVoiceNote({
    required String conversationId,
    required String clientMessageId,
    required RecordedVoiceNote note,
  }) async {
    final storagePath = '$conversationId/$clientMessageId.m4a';
    final result = await _storageAdapter.uploadBytes(
      bucket: SupabaseBuckets.chatMedia,
      path: storagePath,
      bytes: note.bytes,
      contentType: 'audio/mp4',
      upsert: true,
    );
    return switch (result) {
      RequestSuccess(:final requestId, :final duration, :final attempts) =>
        RequestSuccess<String>(
          data: storagePath,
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

  Future<void> dispose() => _recorder.dispose();
}
