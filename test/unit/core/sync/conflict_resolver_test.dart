import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/core/sync/conflict_resolver.dart';
import 'package:yappp/features/messaging/domain/entities/message.dart';
import 'package:yappp/shared/enums/message_status.dart';

void main() {
  const resolver = ConflictResolver();
  final t1 = DateTime.utc(2026, 12, 30, 12);
  final t2 = DateTime.utc(2026, 12, 30, 12, 5);

  group('ConflictResolver', () {
    test('soft-delete tombstone is sticky and cannot resurrect', () {
      final local = Message(
        id: 'm1',
        clientMessageId: 'c1',
        conversationId: 'conv-1',
        senderId: 'u1',
        body: '',
        createdAt: t1,
        deletedAt: t2,
      );
      final incoming = Message(
        id: 'm1',
        clientMessageId: 'c1',
        conversationId: 'conv-1',
        senderId: 'u1',
        body: 'older text',
        createdAt: t1,
      );

      final merged = resolver.resolveMessage(local: local, incoming: incoming);
      expect(merged.isDeleted, isTrue);
      expect(merged.body, isEmpty);
    });

    test('advances message delivery status monotonically', () {
      final local = Message(
        id: 'm1',
        clientMessageId: 'c1',
        conversationId: 'conv-1',
        senderId: 'u1',
        body: 'hi',
        createdAt: t1,
        status: MessageStatus.read,
      );
      final incoming = local.copyWith(status: MessageStatus.sent);

      final merged = resolver.resolveMessage(local: local, incoming: incoming);
      expect(merged.status, MessageStatus.read);
    });

    test('keeps newer editedAt body', () {
      final local = Message(
        id: 'm1',
        clientMessageId: 'c1',
        conversationId: 'conv-1',
        senderId: 'u1',
        body: 'v1',
        createdAt: t1,
        editedAt: t1,
      );
      final incoming = local.copyWith(body: 'v2', editedAt: t2);

      final merged = resolver.resolveMessage(local: local, incoming: incoming);
      expect(merged.body, 'v2');
      expect(merged.editedAt, t2);
    });

    test('read cursor only moves forward', () {
      expect(resolver.resolveReadCursor(existing: t2, incoming: t1), t2);
      expect(resolver.resolveReadCursor(existing: t1, incoming: t2), t2);
      expect(resolver.resolveReadCursor(existing: null, incoming: t1), t1);
    });
  });
}
