import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../logging/app_logger.dart';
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

    await requestPermission();

    await _registeredSub?.cancel();
    _registeredSub = FirebaseMessaging.instance.onRegistered.listen((token) {
      if (token.isEmpty) return;
      _lastToken = token;
      unawaited(_tokenRegistrar.registerToken(token: token));
    });

    try {
      await FirebaseMessaging.instance.register();
    } catch (error) {
      _logger.warning(
        'Failed to register FCM token',
        tag: 'notifications',
        error: error,
      );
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
