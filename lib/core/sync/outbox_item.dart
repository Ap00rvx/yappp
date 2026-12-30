import 'package:equatable/equatable.dart';

/// Represents a queued offline mutation waiting to be synced.
final class OutboxItem extends Equatable {
  const OutboxItem({
    required this.id,
    required this.operationType,
    required this.conversationId,
    required this.idempotencyKey,
    required this.payload,
    required this.createdAt,
    this.attempts = 0,
  });

  final String id;
  final String operationType;
  final String conversationId;
  final String idempotencyKey;
  final Map<String, Object?> payload;
  final DateTime createdAt;
  final int attempts;

  OutboxItem incrementAttempts() => OutboxItem(
    id: id,
    operationType: operationType,
    conversationId: conversationId,
    idempotencyKey: idempotencyKey,
    payload: payload,
    createdAt: createdAt,
    attempts: attempts + 1,
  );

  @override
  List<Object?> get props => [
    id,
    operationType,
    conversationId,
    idempotencyKey,
    payload,
    createdAt,
    attempts,
  ];
}
