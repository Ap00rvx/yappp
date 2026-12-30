import 'outbox_item.dart';

/// Abstraction for durable offline operation queues (swap in Drift SQLite later).
abstract interface class OutboxStore {
  Future<List<OutboxItem>> loadPending();
  Future<void> enqueue(OutboxItem item);
  Future<void> update(OutboxItem item);
  Future<void> remove(String id);
  Future<void> clear();
}

/// Fast in-memory implementation used for tests and default wiring.
final class InMemoryOutboxStore implements OutboxStore {
  final List<OutboxItem> _items = <OutboxItem>[];

  @override
  Future<List<OutboxItem>> loadPending() async {
    final sorted = List<OutboxItem>.of(_items)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return sorted;
  }

  @override
  Future<void> enqueue(OutboxItem item) async {
    final exists = _items.any((e) => e.idempotencyKey == item.idempotencyKey);
    if (!exists) _items.add(item);
  }

  @override
  Future<void> update(OutboxItem item) async {
    final idx = _items.indexWhere((e) => e.id == item.id);
    if (idx != -1) _items[idx] = item;
  }

  @override
  Future<void> remove(String id) async {
    _items.removeWhere((e) => e.id == id);
  }

  @override
  Future<void> clear() async => _items.clear();
}
