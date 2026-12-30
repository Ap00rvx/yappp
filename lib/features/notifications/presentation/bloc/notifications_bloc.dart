import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notifications_repository.dart';

sealed class NotificationsEvent extends Equatable {
  const NotificationsEvent();
  @override
  List<Object?> get props => const [];
}

final class NotificationsLoadRequested extends NotificationsEvent {
  const NotificationsLoadRequested(this.userId);
  final String userId;

  @override
  List<Object?> get props => [userId];
}

final class NotificationMarkReadRequested extends NotificationsEvent {
  const NotificationMarkReadRequested(this.notificationId);
  final String notificationId;

  @override
  List<Object?> get props => [notificationId];
}

final class NotificationsMarkAllReadRequested extends NotificationsEvent {
  const NotificationsMarkAllReadRequested(this.userId);
  final String userId;

  @override
  List<Object?> get props => [userId];
}

final class NotificationsState extends Equatable {
  const NotificationsState({
    this.items = const <AppNotification>[],
    this.isLoading = false,
    this.failure,
  });

  final List<AppNotification> items;
  final bool isLoading;
  final AppFailure? failure;

  int get unreadCount => items.where((n) => n.isUnread).length;
  bool get hasUnread => unreadCount > 0;

  NotificationsState copyWith({
    List<AppNotification>? items,
    bool? isLoading,
    AppFailure? failure,
    bool clearFailure = false,
  }) => NotificationsState(
    items: items ?? this.items,
    isLoading: isLoading ?? this.isLoading,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  List<Object?> get props => [items, isLoading, failure];
}

final class NotificationsBloc
    extends Bloc<NotificationsEvent, NotificationsState> {
  NotificationsBloc({required NotificationsRepository repository})
    : _repository = repository,
      super(const NotificationsState()) {
    on<NotificationsLoadRequested>(_onLoad, transformer: restartable());
    on<NotificationMarkReadRequested>(_onMarkRead, transformer: sequential());
    on<NotificationsMarkAllReadRequested>(
      _onMarkAllRead,
      transformer: droppable(),
    );
  }

  final NotificationsRepository _repository;

  Future<void> _onLoad(
    NotificationsLoadRequested event,
    Emitter<NotificationsState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, clearFailure: true));
    final result = await _repository.fetchNotifications(event.userId);
    switch (result) {
      case RequestSuccess(:final data):
        emit(state.copyWith(items: data, isLoading: false));
      case RequestFailure(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
      case RequestCancelled():
        emit(state.copyWith(isLoading: false));
    }
  }

  Future<void> _onMarkRead(
    NotificationMarkReadRequested event,
    Emitter<NotificationsState> emit,
  ) async {
    final now = DateTime.now().toUtc();
    final updated = state.items
        .map((n) => n.id == event.notificationId ? n.copyWith(readAt: now) : n)
        .toList(growable: false);
    emit(state.copyWith(items: updated));
    await _repository.markRead(event.notificationId);
  }

  Future<void> _onMarkAllRead(
    NotificationsMarkAllReadRequested event,
    Emitter<NotificationsState> emit,
  ) async {
    final now = DateTime.now().toUtc();
    final updated = state.items
        .map((n) => n.isUnread ? n.copyWith(readAt: now) : n)
        .toList(growable: false);
    emit(state.copyWith(items: updated));
    await _repository.markAllRead(event.userId);
  }
}
