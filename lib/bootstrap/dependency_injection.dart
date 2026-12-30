import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../core/constants/app_constants.dart';
import '../core/errors/error_mapper.dart';
import '../core/logging/app_logger.dart';
import '../core/logging/crash_reporter.dart';
import '../core/logging/log_redactor.dart';
import '../core/logging/request_metrics.dart';
import '../core/networking/adapters/rest_http_adapter.dart';
import '../core/networking/adapters/supabase_adapters.dart';
import '../core/networking/connectivity/connectivity_monitor.dart';
import '../core/networking/request_manager/request_adapter.dart';
import '../core/networking/request_manager/request_manager_impl.dart';
import '../core/networking/request_queue/priority_request_queue.dart';
import '../core/networking/retry/retry_engine.dart';
import '../core/notifications/firebase_notification_service.dart';
import '../core/notifications/notification_service.dart';
import '../core/realtime/realtime_manager.dart';
import '../core/storage/secure_storage.dart';
import '../core/supabase/supabase_error_mapper.dart';
import '../core/supabase/supabase_gateway.dart';
import '../core/sync/conflict_resolver.dart';
import '../core/sync/outbox_store.dart';
import '../core/utils/clock.dart';
import '../core/utils/id_generator.dart';
import '../features/auth/data/datasources/auth_remote_datasource.dart';
import '../features/auth/data/repositories/auth_repository_impl.dart';
import '../features/auth/domain/repositories/auth_repository.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/auth/presentation/bloc/auth_event.dart';
import '../features/contacts/data/datasources/friends_remote_datasource.dart';
import '../features/contacts/data/repositories/friends_repository_impl.dart';
import '../features/contacts/domain/repositories/friends_repository.dart';
import '../features/contacts/presentation/bloc/contacts_bloc.dart';
import '../features/conversations/data/datasources/conversations_remote_datasource.dart';
import '../features/conversations/data/repositories/conversations_repository_impl.dart';
import '../features/conversations/domain/repositories/conversations_repository.dart';
import '../features/conversations/presentation/bloc/conversations_bloc.dart';
import '../features/groups/data/datasources/groups_remote_datasource.dart';
import '../features/groups/data/repositories/groups_repository_impl.dart';
import '../features/groups/domain/repositories/groups_repository.dart';
import '../features/media/data/media_service.dart';
import '../features/media/data/voice_note_service.dart';
import '../features/messaging/data/datasources/messaging_remote_datasource.dart';
import '../features/messaging/data/repositories/messaging_repository_impl.dart';
import '../features/messaging/domain/repositories/messaging_repository.dart';
import '../features/messaging/presentation/bloc/messaging_bloc.dart';
import '../features/notifications/data/datasources/notifications_remote_datasource.dart';
import '../features/notifications/data/repositories/notifications_repository_impl.dart';
import '../features/notifications/domain/repositories/notifications_repository.dart';
import '../features/notifications/presentation/bloc/notifications_bloc.dart';
import '../features/posts/data/datasources/posts_remote_datasource.dart';
import '../features/posts/data/repositories/posts_repository_impl.dart';
import '../features/posts/domain/repositories/posts_repository.dart';
import '../features/posts/presentation/bloc/posts_bloc.dart';
import '../features/profile/data/datasources/profile_remote_datasource.dart';
import '../features/profile/data/repositories/profile_repository_impl.dart';
import '../features/profile/domain/repositories/profile_repository.dart';
import '../features/profile/presentation/bloc/profile_bloc.dart';
import 'environment.dart';

/// Single composition root for `yappp`.
///
/// Uses `get_it` for dependency injection (no Riverpod, no `package:provider`).
final GetIt sl = GetIt.instance;

/// Registers all core, networking, Supabase, and feature dependencies (Phases 1–4).
Future<void> configureDependencies({
  required EnvironmentConfig environment,
  CrashReporter crashReporter = const NoOpCrashReporter(),
  ConnectivityMonitor? connectivityMonitor,
  SecureStorage? secureStorage,
  SupabaseGateway? supabaseGateway,
  AuthRepository? authRepository,
  ProfileRepository? profileRepository,
  FriendsRepository? friendsRepository,
  ConversationsRepository? conversationsRepository,
  MessagingRepository? messagingRepository,
  PostsRepository? postsRepository,
  SessionRefresher? sessionRefresher,
  bool reset = false,
}) async {
  if (reset) {
    await sl.reset();
  }

  sl
    ..registerSingleton<EnvironmentConfig>(environment)
    ..registerLazySingleton<Clock>(SystemClock.new)
    ..registerLazySingleton<IdGenerator>(UuidV7Generator.new)
    ..registerLazySingleton<LogRedactor>(LogRedactor.new)
    ..registerSingleton<CrashReporter>(crashReporter)
    ..registerLazySingleton<SecureStorage>(
      () => secureStorage ?? FlutterSecureStorageImpl(),
    )
    ..registerLazySingleton<AppLogger>(
      () => AppLogger(
        minLevel: LogLevel.info,
        redactor: sl<LogRedactor>(),
        crashReporter: sl<CrashReporter>(),
      ),
    )
    ..registerLazySingleton<ErrorMapper>(SupabaseErrorMapper.new)
    ..registerLazySingleton<RequestMetrics>(RequestMetrics.new)
    ..registerLazySingleton<ConnectivityMonitor>(
      () => connectivityMonitor ?? DefaultConnectivityMonitor(),
      dispose: (monitor) => monitor.dispose(),
    )
    ..registerLazySingleton<PriorityRequestQueue>(PriorityRequestQueue.new)
    ..registerLazySingleton<RetryEngine>(RetryEngine.new);

  if (supabaseGateway != null) {
    sl.registerSingleton<SupabaseGateway>(supabaseGateway);
  }

  sl
    ..registerLazySingleton<RequestManager>(
      () => DefaultRequestManager(
        queue: sl<PriorityRequestQueue>(),
        retryEngine: sl<RetryEngine>(),
        connectivityMonitor: sl<ConnectivityMonitor>(),
        logger: sl<AppLogger>(),
        metrics: sl<RequestMetrics>(),
        idGenerator: sl<IdGenerator>(),
        clock: sl<Clock>(),
        errorMapper: sl<ErrorMapper>(),
        sessionRefresher:
            sessionRefresher ??
            (sl.isRegistered<SupabaseGateway>() ? sl<SupabaseGateway>() : null),
      ),
    )
    ..registerLazySingleton<RestHttpAdapter>(
      () => RestHttpAdapter(
        dio: Dio(
          BaseOptions(
            baseUrl: environment.apiBaseUrl,
            connectTimeout: AppConstants.defaultRequestTimeout,
            receiveTimeout: AppConstants.defaultRequestTimeout,
            sendTimeout: AppConstants.defaultRequestTimeout,
          ),
        ),
        errorMapper: sl<ErrorMapper>(),
      ),
    );

  if (sl.isRegistered<SupabaseGateway>()) {
    sl
      ..registerLazySingleton<RealtimeManager>(
        () => SupabaseRealtimeManager(
          gateway: sl<SupabaseGateway>(),
          logger: sl<AppLogger>(),
        ),
        dispose: (manager) => manager.disposeAll(),
      )
      ..registerLazySingleton<SupabaseDbAdapter>(
        () => SupabaseDbAdapter(
          gateway: sl<SupabaseGateway>(),
          requestManager: sl<RequestManager>(),
        ),
      )
      ..registerLazySingleton<SupabaseAuthAdapter>(
        () => SupabaseAuthAdapter(
          gateway: sl<SupabaseGateway>(),
          requestManager: sl<RequestManager>(),
        ),
      )
      ..registerLazySingleton<SupabaseStorageAdapter>(
        () => SupabaseStorageAdapter(
          gateway: sl<SupabaseGateway>(),
          requestManager: sl<RequestManager>(),
        ),
      )
      ..registerLazySingleton<SupabaseEdgeAdapter>(
        () => SupabaseEdgeAdapter(
          gateway: sl<SupabaseGateway>(),
          requestManager: sl<RequestManager>(),
        ),
      )
      ..registerLazySingleton<MediaService>(
        () => MediaService(
          storageAdapter: sl<SupabaseStorageAdapter>(),
          idGenerator: sl<IdGenerator>(),
          logger: sl<AppLogger>(),
        ),
      )
      ..registerLazySingleton<VoiceNoteService>(
        () => VoiceNoteService(
          storageAdapter: sl<SupabaseStorageAdapter>(),
          idGenerator: sl<IdGenerator>(),
          logger: sl<AppLogger>(),
        ),
        dispose: (service) => service.dispose(),
      )
      ..registerLazySingleton<DeviceTokenRegistrar>(
        () => SupabaseDeviceTokenRegistrar(dbAdapter: sl<SupabaseDbAdapter>()),
      )
      ..registerLazySingleton<NotificationService>(
        () => FirebaseNotificationService(
          tokenRegistrar: sl<DeviceTokenRegistrar>(),
          logger: sl<AppLogger>(),
        ),
        dispose: (service) {
          if (service is FirebaseNotificationService) {
            service.dispose();
          }
        },
      );
  }

  if (authRepository != null) {
    sl.registerSingleton<AuthRepository>(authRepository);
  } else if (sl.isRegistered<SupabaseGateway>()) {
    sl.registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(
        AuthRemoteDataSource(
          gateway: sl<SupabaseGateway>(),
          authAdapter: sl<SupabaseAuthAdapter>(),
          environment: sl<EnvironmentConfig>(),
        ),
      ),
    );
  }

  if (profileRepository != null) {
    sl.registerSingleton<ProfileRepository>(profileRepository);
  } else if (sl.isRegistered<SupabaseDbAdapter>()) {
    sl.registerLazySingleton<ProfileRepository>(
      () => ProfileRepositoryImpl(
        ProfileRemoteDataSource(sl<SupabaseDbAdapter>()),
      ),
    );
  }

  if (conversationsRepository != null) {
    sl.registerSingleton<ConversationsRepository>(conversationsRepository);
  } else if (sl.isRegistered<SupabaseDbAdapter>()) {
    sl.registerLazySingleton<ConversationsRepository>(
      () => ConversationsRepositoryImpl(
        ConversationsRemoteDataSource(sl<SupabaseDbAdapter>()),
      ),
    );
  }

  if (messagingRepository != null) {
    sl.registerSingleton<MessagingRepository>(messagingRepository);
  } else if (sl.isRegistered<SupabaseDbAdapter>()) {
    sl.registerLazySingleton<MessagingRepository>(
      () => MessagingRepositoryImpl(
        MessagingRemoteDataSource(sl<SupabaseDbAdapter>()),
      ),
    );
  }

  if (postsRepository != null) {
    sl.registerSingleton<PostsRepository>(postsRepository);
  } else if (sl.isRegistered<SupabaseDbAdapter>()) {
    sl.registerLazySingleton<PostsRepository>(
      () => PostsRepositoryImpl(PostsRemoteDataSource(sl<SupabaseDbAdapter>())),
    );
  }

  if (sl.isRegistered<PostsRepository>()) {
    sl.registerFactory<PostsBloc>(
      () => PostsBloc(
        repository: sl<PostsRepository>(),
        idGenerator: sl<IdGenerator>(),
        clock: sl<Clock>(),
      ),
    );
  }

  if (sl.isRegistered<AuthRepository>()) {
    sl.registerLazySingleton<AuthBloc>(
      () =>
          AuthBloc(repository: sl<AuthRepository>())
            ..add(const AuthSubscriptionRequested()),
      dispose: (bloc) => bloc.close(),
    );
  }

  if (friendsRepository != null) {
    sl.registerSingleton<FriendsRepository>(friendsRepository);
  } else if (sl.isRegistered<SupabaseDbAdapter>()) {
    sl.registerLazySingleton<FriendsRepository>(
      () => FriendsRepositoryImpl(
        FriendsRemoteDataSource(sl<SupabaseDbAdapter>()),
      ),
    );
  }

  if (sl.isRegistered<ProfileRepository>()) {
    sl.registerFactory<ProfileBloc>(
      () => ProfileBloc(repository: sl<ProfileRepository>()),
    );
  }

  if (sl.isRegistered<ProfileRepository>() &&
      sl.isRegistered<FriendsRepository>()) {
    sl.registerFactory<ContactsBloc>(
      () => ContactsBloc(
        profileRepository: sl<ProfileRepository>(),
        friendsRepository: sl<FriendsRepository>(),
      ),
    );
  }

  if (sl.isRegistered<SupabaseDbAdapter>()) {
    sl
      ..registerLazySingleton<GroupsRepository>(
        () => GroupsRepositoryImpl(
          GroupsRemoteDataSource(sl<SupabaseDbAdapter>()),
        ),
      )
      ..registerLazySingleton<NotificationsRepository>(
        () => NotificationsRepositoryImpl(
          NotificationsRemoteDataSource(sl<SupabaseDbAdapter>()),
        ),
      );
  }

  if (sl.isRegistered<NotificationsRepository>()) {
    sl.registerFactory<NotificationsBloc>(
      () => NotificationsBloc(repository: sl<NotificationsRepository>()),
    );
  }

  if (sl.isRegistered<ConversationsRepository>()) {
    sl.registerFactory<ConversationsBloc>(
      () => ConversationsBloc(repository: sl<ConversationsRepository>()),
    );
  }

  sl
    ..registerLazySingleton<ConflictResolver>(ConflictResolver.new)
    ..registerLazySingleton<OutboxStore>(InMemoryOutboxStore.new);

  if (sl.isRegistered<MessagingRepository>()) {
    sl.registerFactoryParam<MessagingBloc, String, String>(
      (conversationId, currentUserId) => MessagingBloc(
        repository: sl<MessagingRepository>(),
        conversationId: conversationId,
        currentUserId: currentUserId,
        idGenerator: sl<IdGenerator>(),
        clock: sl<Clock>(),
        realtimeManager: sl.isRegistered<RealtimeManager>()
            ? sl<RealtimeManager>()
            : const NoOpRealtimeManager(),
        conflictResolver: sl<ConflictResolver>(),
      ),
    );
  }
}
