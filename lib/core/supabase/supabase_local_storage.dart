import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/storage_keys.dart';
import '../storage/secure_storage.dart';

/// Stores Supabase Auth session tokens inside [SecureStorage] instead of
/// plain-text `SharedPreferences`.
final class SecureSupabaseLocalStorage extends LocalStorage {
  SecureSupabaseLocalStorage(this._secureStorage);

  final SecureStorage _secureStorage;

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() =>
      _secureStorage.read(StorageKeys.supabaseSession);

  @override
  Future<bool> hasAccessToken() =>
      _secureStorage.containsKey(StorageKeys.supabaseSession);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _secureStorage.write(StorageKeys.supabaseSession, persistSessionString);

  @override
  Future<void> removePersistedSession() =>
      _secureStorage.delete(StorageKeys.supabaseSession);
}
