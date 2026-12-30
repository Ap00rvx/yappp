import 'package:equatable/equatable.dart';

/// Cursor-based page wrapper used across messaging, conversations, and feeds.
final class PaginatedResult<T> extends Equatable {
  const PaginatedResult({
    required this.items,
    required this.hasMore,
    this.nextCursor,
  });

  final List<T> items;
  final bool hasMore;
  final String? nextCursor;

  @override
  List<Object?> get props => [items, hasMore, nextCursor];
}
