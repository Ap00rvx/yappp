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

  /// Broadcasts the currently online user IDs tracked on the global presence channel.
  Stream<Set<String>> get onlineUserIds;

  /// Latest snapshot of online user IDs.
  Set<String> get currentOnlineUserIds;

  /// Starts tracking [userId] on the shared presence channel.
  Future<void> trackPresence(String userId);

  /// Stops tracking presence on the shared channel.
  Future<void> stopPresence();

  /// Streams newly inserted `public.notifications` rows for [userId].
  Stream<Map<String, Object?>> watchNotifications(String userId);

  /// Releases the notifications channel for [userId].
  Future<void> releaseNotifications(String userId);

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
  final Map<String, StreamController<Map<String, Object?>>>
  _notificationControllers = <String, StreamController<Map<String, Object?>>>{};
  final Map<String, RealtimeChannel> _notificationChannels =
      <String, RealtimeChannel>{};
  final StreamController<String> _reconnectedController =
      StreamController<String>.broadcast();
  final StreamController<Set<String>> _presenceController =
      StreamController<Set<String>>.broadcast();
  Set<String> _onlineUserIds = const <String>{};
  RealtimeChannel? _presenceChannel;
  String? _trackedUserId;

  @override
  Stream<String> get reconnectedConversations => _reconnectedController.stream;

  @override
  Stream<Set<String>> get onlineUserIds => _presenceController.stream;

  @override
  Set<String> get currentOnlineUserIds => _onlineUserIds;

  @override
  Future<void> trackPresence(String userId) async {
    if (userId.isEmpty || _trackedUserId == userId) return;
    await stopPresence();
    _trackedUserId = userId;

    final channel = _gateway.client.channel(
      'presence:global',
      opts: const RealtimeChannelConfig(self: true),
    );
    _presenceChannel = channel;

    void emitSnapshot() {
      final state = channel.presenceState();
      final next = <String>{};
      for (final item in state) {
        for (final p in item.presences) {
          final uid = p.payload['user_id'] as String?;
          if (uid != null && uid.isNotEmpty) next.add(uid);
        }
      }
      _onlineUserIds = Set<String>.unmodifiable(next);
      if (!_presenceController.isClosed) {
        _presenceController.add(_onlineUserIds);
      }
    }

    channel
      ..onPresenceSync((_) => emitSnapshot())
      ..onPresenceJoin((_) => emitSnapshot())
      ..onPresenceLeave((_) => emitSnapshot())
      ..subscribe((status, _) {
        if (status == RealtimeSubscribeStatus.subscribed) {
          unawaited(
            channel.track({
              'user_id': userId,
              'online_at': DateTime.now().toUtc().toIso8601String(),
            }),
          );
        }
      });
  }

  @override
  Future<void> stopPresence() async {
    final channel = _presenceChannel;
    _presenceChannel = null;
    _trackedUserId = null;
    _onlineUserIds = const <String>{};
    if (channel != null) {
      await _gateway.client.removeChannel(channel);
    }
    if (!_presenceController.isClosed) {
      _presenceController.add(_onlineUserIds);
    }
  }

  @override
  Stream<Map<String, Object?>> watchNotifications(String userId) {
    // ignore: close_sinks
    final existing = _notificationControllers[userId];
    if (existing != null && !existing.isClosed) {
      return existing.stream;
    }

    // Closed via releaseNotifications() or disposeAll().
    // ignore: close_sinks
    final controller = StreamController<Map<String, Object?>>.broadcast();
    final channel = _gateway.client.channel('notifications:$userId')
      ..onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'notifications',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'recipient_id',
          value: userId,
        ),
        callback: (payload) {
          if (!controller.isClosed) {
            controller.add(Map<String, Object?>.from(payload.newRecord));
          }
        },
      )
      ..subscribe();

    _notificationControllers[userId] = controller;
    _notificationChannels[userId] = channel;
    return controller.stream;
  }

  @override
  Future<void> releaseNotifications(String userId) async {
    final channel = _notificationChannels.remove(userId);
    final controller = _notificationControllers.remove(userId);
    if (channel != null) {
      await _gateway.client.removeChannel(channel);
    }
    if (controller != null && !controller.isClosed) {
      await controller.close();
    }
  }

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
    await stopPresence();
    for (final userId in List<String>.of(_notificationControllers.keys)) {
      await releaseNotifications(userId);
    }
    final entries = List<_ChannelEntry>.of(_channels.values);
    _channels.clear();
    for (final entry in entries) {
      entry.graceTimer?.cancel();
      await _gateway.client.removeChannel(entry.channel);
      await entry.controller.close();
    }
    await _reconnectedController.close();
    await _presenceController.close();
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
  Stream<Set<String>> get onlineUserIds => const Stream<Set<String>>.empty();

  @override
  Set<String> get currentOnlineUserIds => const <String>{};

  @override
  Future<void> trackPresence(String userId) async {}

  @override
  Future<void> stopPresence() async {}

  @override
  Stream<Map<String, Object?>> watchNotifications(String userId) =>
      const Stream<Map<String, Object?>>.empty();

  @override
  Future<void> releaseNotifications(String userId) async {}

  @override
  Future<void> disposeAll() async {}
}
