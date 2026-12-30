import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../logging/app_logger.dart';
import '../networking/request_manager/request_result.dart';
import 'notification_service.dart';

/// Firebase Cloud Messaging implementation backed by [DeviceTokenRegistrar]
/// so tokens are automatically persisted to `public.user_devices`.
final class FirebaseNotificationService implements NotificationService {
  FirebaseNotificationService({
    required DeviceTokenRegistrar tokenRegistrar,
    required AppLogger logger,
  }) : _tokenRegistrar = tokenRegistrar,
       _logger = logger;

  final DeviceTokenRegistrar _tokenRegistrar;
  final AppLogger _logger;
  StreamSubscription<String>? _registeredSub;
  String? _lastToken;
  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await Firebase.initializeApp();
      _initialized = true;
    } catch (error, stackTrace) {
      _logger.warning(
        'Firebase initialization skipped or failed',
        tag: 'notifications',
        error: error,
        stackTrace: stackTrace,
      );
      return;
    }

    final granted = await requestPermission();
    _logger.info(
      'Notification permission status',
      tag: 'notifications',
      data: {'granted': granted},
    );

    await _registeredSub?.cancel();
    _registeredSub = FirebaseMessaging.instance.onRegistered.listen((token) {
      unawaited(_syncToken(token, source: 'onRegistered'));
    });

    try {
      await FirebaseMessaging.instance.register();
    } catch (error) {
      _logger.warning(
        'FirebaseMessaging.register() failed',
        tag: 'notifications',
        error: error,
      );
    }

    // Fallback: if Android already cached a token before this launch,
    // onRegistered may not fire again until rotation.
    if (_lastToken == null || _lastToken!.isEmpty) {
      try {
        // ignore: deprecated_member_use
        final cached = await FirebaseMessaging.instance.getToken();
        if (cached != null && cached.isNotEmpty) {
          await _syncToken(cached, source: 'getToken');
        } else {
          _logger.warning('No FCM token returned yet', tag: 'notifications');
        }
      } catch (error) {
        _logger.warning(
          'Fallback getToken() failed',
          tag: 'notifications',
          error: error,
        );
      }
    }
  }

  Future<void> _syncToken(String token, {required String source}) async {
    if (token.isEmpty || token == _lastToken) return;
    _lastToken = token;

    final result = await _tokenRegistrar.registerToken(token: token);
    switch (result) {
      case RequestSuccess():
        _logger.info(
          'FCM device token saved to Supabase',
          tag: 'notifications',
          data: {'source': source, 'length': token.length},
        );
      case RequestFailure(:final failure):
        _lastToken = null;
        _logger.warning(
          'Failed to save FCM device token',
          tag: 'notifications',
          data: {'source': source, 'code': failure.code},
          error: failure.message,
        );
      case RequestCancelled():
        _lastToken = null;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!_initialized) return false;
    final settings = await FirebaseMessaging.instance.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<String?> getPushToken() async => _lastToken;

  @override
  Future<void> showLocalNotification({
    required String title,
    required String body,
    String? conversationId,
  }) async {
    _logger.info(
      'Foreground push received',
      tag: 'notifications',
      data: {'title': title, 'conversationId': conversationId},
    );
  }

  Future<void> dispose() async {
    await _registeredSub?.cancel();
    _registeredSub = null;
  }
}
