import '../../domain/entities/app_notification.dart';

final class NotificationDto {
  const NotificationDto._();

  static AppNotification fromJson(Map<String, Object?> json) {
    final typeRaw = (json['type'] as String?) ?? 'message';
    final createdRaw = json['created_at'] as String?;
    final readRaw = json['read_at'] as String?;

    return AppNotification(
      id: json['id']! as String,
      recipientId: json['recipient_id']! as String,
      actorId: json['actor_id'] as String?,
      type: switch (typeRaw) {
        'contact' => AppNotificationType.contact,
        'group' => AppNotificationType.group,
        'reaction' => AppNotificationType.reaction,
        _ => AppNotificationType.message,
      },
      payload: json['payload'] is Map
          ? Map<String, Object?>.from(json['payload']! as Map)
          : const <String, Object?>{},
      createdAt: createdRaw == null
          ? DateTime.now().toUtc()
          : DateTime.parse(createdRaw).toUtc(),
      readAt: readRaw == null ? null : DateTime.tryParse(readRaw)?.toUtc(),
    );
  }
}
