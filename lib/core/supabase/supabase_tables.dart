/// Centralized Supabase table and storage bucket names.
final class SupabaseTables {
  const SupabaseTables._();

  static const String profiles = 'profiles';
  static const String userSettings = 'user_settings';
  static const String userDevices = 'user_devices';
  static const String userContacts = 'user_contacts';
  static const String userBlocks = 'user_blocks';
  static const String userPresence = 'user_presence';
  static const String conversations = 'conversations';
  static const String conversationMembers = 'conversation_members';
  static const String messages = 'messages';
  static const String messageAttachments = 'message_attachments';
  static const String messageReactions = 'message_reactions';
  static const String messageReadReceipts = 'message_read_receipts';
  static const String notifications = 'notifications';
  static const String posts = 'posts';
}

final class SupabaseBuckets {
  const SupabaseBuckets._();

  static const String avatars = 'avatars';
  static const String chatMedia = 'chat-media';
  static const String postMedia = 'post-media';
}

final class SupabaseFunctions {
  const SupabaseFunctions._();

  static const String registerDevice = 'register-device';
  static const String sendPushNotification = 'send-push-notification';
  static const String deleteAccount = 'delete-account';
}
