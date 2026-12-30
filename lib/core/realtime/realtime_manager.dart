import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../logging/app_logger.dart';
import '../supabase/supabase_gateway.dart';
import '../supabase/supabase_tables.dart';
import 'realtime_events.dart';

/// Dedicated manager for long-lived Supabase Realtime channels.
///
/// Separate from `RequestManager` because WebSocket subscriptions are
/// persistent streams, not request-response operations.
abstract interface class RealtimeManager {
  /// Reference-counted stream for a single active conversation.
  Stream<RealtimeEvent> watchConversation(String conversationId);

  /// Releases one reference to [conversationId]; tears down when count hits 0.
  Future<void> releaseConversation(String conversationId);

  /// Broadcasts a throttled typing indicator without writing to PostgreSQL.
  Future<void> sendTyping({
    required String conversationId,
    required String userId,
    required bool isTyping,
  });

  /// Emits conversation IDs when a channel reconnects so `SyncEngine` can catch up.
  Stream<String> get reconnectedConversations;

  /// Tears down all active channels (called on logout or app termination).
  Future<void> disposeAll();
}

final class _ChannelEntry {
  _ChannelEntry({required this.channel, required this.controller});

  final RealtimeChannel channel;
  final StreamController<RealtimeEvent> controller;
  int refCount = 0;
  bool everSubscribed = false;
  DateTime? lastTypingSentAt;
  Timer? graceTimer;
}

final class SupabaseRealtimeManager implements RealtimeManager {
  SupabaseRealtimeManager({
    required SupabaseGateway gateway,
    required AppLogger logger,
    Duration releaseGracePeriod = const Duration(seconds: 5),
    Duration typingThrottle = const Duration(seconds: 2),
  }) : _gateway = gateway,
       _logger = logger,
       _releaseGracePeriod = releaseGracePeriod,
       _typingThrottle = typingThrottle;

  final SupabaseGateway _gateway;
  final AppLogger _logger;
  final Duration _releaseGracePeriod;
  final Duration _typingThrottle;

  final Map<String, _ChannelEntry> _channels = <String, _ChannelEntry>{};
  final StreamController<String> _reconnectedController =
      StreamController<String>.broadcast();

  @override
  Stream<String> get reconnectedConversations => _reconnectedController.stream;

  @override
  Stream<RealtimeEvent> watchConversation(String conversationId) {
    final existing = _channels[conversationId];
    if (existing != null) {
      existing.graceTimer?.cancel();
      existing.graceTimer = null;
      existing.refCount++;
      return existing.controller.stream;
    }

    // Closed via releaseConversation() grace timer or disposeAll().
    // ignore: close_sinks
    final controller = StreamController<RealtimeEvent>.broadcast();
    final channel = _gateway.client.channel('conversation:$conversationId');
    final entry = _ChannelEntry(channel: channel, controller: controller)
      ..refCount = 1;

    channel
      ..onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: SupabaseTables.messages,
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'conversation_id',
          value: conversationId,
        ),
        callback: (payload) {
          if (!controller.isClosed) {
            controller.add(
              RealtimeMessageEvent(
                conversationId: conversationId,
                payload: Map<String, Object?>.from(payload.newRecord),
                isUpdate: false,
              ),
            );
          }
        },
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: SupabaseTables.messages,
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'conversation_id',
          value: conversationId,
        ),
        callback: (payload) {
          if (!controller.isClosed) {
            controller.add(
              RealtimeMessageEvent(
                conversationId: conversationId,
                payload: Map<String, Object?>.from(payload.newRecord),
                isUpdate: true,
              ),
            );
          }
        },
      )
      ..onBroadcast(
        event: 'typing',
        callback: (payload) {
          final userId = payload['user_id'] as String?;
          final isTyping = (payload['is_typing'] as bool?) ?? false;
          if (userId != null && !controller.isClosed) {
            controller.add(
              RealtimeTypingEvent(
                conversationId: conversationId,
                userId: userId,
                isTyping: isTyping,
              ),
            );
          }
        },
      )
      ..subscribe((status, error) {
        if (status == RealtimeSubscribeStatus.subscribed) {
          if (entry.everSubscribed) {
            _logger.info(
              'Realtime channel reconnected',
              tag: 'realtime',
              data: {'conversationId': conversationId},
            );
            if (!controller.isClosed) {
              controller.add(RealtimeReconnectedEvent(conversationId));
            }
            if (!_reconnectedController.isClosed) {
              _reconnectedController.add(conversationId);
            }
          }
          entry.everSubscribed = true;
        } else if (status == RealtimeSubscribeStatus.channelError ||
            status == RealtimeSubscribeStatus.timedOut) {
          _logger.warning(
            'Realtime channel status: ${status.name}',
            tag: 'realtime',
            data: {'conversationId': conversationId},
            error: error,
          );
        }
      });

    _channels[conversationId] = entry;
    return controller.stream;
  }

  @override
  Future<void> releaseConversation(String conversationId) async {
    final entry = _channels[conversationId];
    if (entry == null) return;

    entry.refCount = (entry.refCount - 1).clamp(0, 999);
    if (entry.refCount > 0) return;

    entry.graceTimer?.cancel();
    entry.graceTimer = Timer(_releaseGracePeriod, () {
      if (entry.refCount == 0 && identical(_channels[conversationId], entry)) {
        _channels.remove(conversationId);
        unawaited(_gateway.client.removeChannel(entry.channel));
        unawaited(entry.controller.close());
      }
    });
  }

  @override
  Future<void> sendTyping({
    required String conversationId,
    required String userId,
    required bool isTyping,
  }) async {
    final entry = _channels[conversationId];
    if (entry == null) return;

    final now = DateTime.now().toUtc();
    if (isTyping &&
        entry.lastTypingSentAt != null &&
        now.difference(entry.lastTypingSentAt!) < _typingThrottle) {
      return;
    }
    entry.lastTypingSentAt = isTyping ? now : null;

    await entry.channel.sendBroadcastMessage(
      event: 'typing',
      payload: {'user_id': userId, 'is_typing': isTyping},
    );
  }

  @override
  Future<void> disposeAll() async {
    final entries = List<_ChannelEntry>.of(_channels.values);
    _channels.clear();
    for (final entry in entries) {
      entry.graceTimer?.cancel();
      await _gateway.client.removeChannel(entry.channel);
      await entry.controller.close();
    }
    await _reconnectedController.close();
  }
}

/// Safe no-op implementation used when Supabase isn't initialized (e.g. tests).
final class NoOpRealtimeManager implements RealtimeManager {
  const NoOpRealtimeManager();

  @override
  Stream<RealtimeEvent> watchConversation(String conversationId) =>
      const Stream<RealtimeEvent>.empty();

  @override
  Future<void> releaseConversation(String conversationId) async {}

  @override
  Future<void> sendTyping({
    required String conversationId,
    required String userId,
    required bool isTyping,
  }) async {}

  @override
  Stream<String> get reconnectedConversations => const Stream<String>.empty();

  @override
  Future<void> disposeAll() async {}
}
