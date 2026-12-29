import 'package:uuid/uuid.dart';

/// Generates time-sortable UUIDv7 identifiers for client messages and requests.
abstract interface class IdGenerator {
  String nextId();
}

final class UuidV7Generator implements IdGenerator {
  const UuidV7Generator([Uuid? uuid]) : _uuid = uuid ?? const Uuid();

  final Uuid _uuid;

  @override
  String nextId() => _uuid.v7();
}
