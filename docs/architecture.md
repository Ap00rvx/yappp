# `yappp` — Architecture Proposal

> **Project baseline:** Flutter `3.41.6` (stable), Dart `3.11.4`, Android-first (`com.apurva.yapp.yappp`, `minSdk 24`, `compileSdk 36`, `targetSdk 36`, `ndk 28.2.13676358`), structured to support future **iOS** and **Web** targets without refactoring core layers.
> **Status:** Proposal for architectural approval — **no implementation files have been generated yet**.

---

## 1. Overall Architecture Proposal

`yappp` will be built using **Feature-First Clean Architecture** with a **strictly centralized infrastructure core**:

- **Presentation layer** owns dark-first UI, expressive micro-interactions, animations, and view-only state bindings via **BLoC / Cubit** (`flutter_bloc`). Zero business logic, zero Supabase types, zero network calls.
- **Application layer** (lightweight — only where cross-feature orchestration or optimistic workflows exist, e.g., sending a message that writes locally, enqueues an outbox job, and triggers reconciliation) lives inside feature `application/` or inside feature `Bloc` classes to avoid gratuitous pass-through classes.
- **Domain layer** owns pure Dart entities, value objects, repository interfaces, and focused use cases (for non-trivial business rules). Zero dependency on Flutter, Drift, or Supabase.
- **Data layer** owns DTOs/mappers, Drift local data sources, remote data sources (calling through the `RequestManager`), and repository implementations.
- **Core infrastructure** owns cross-cutting capabilities: environment config, errors, logging/observability, `RequestManager` (with queue, retry, cancellation, deduplication, and connectivity), Drift local database, secure storage, `SupabaseGateway`, and the dedicated `RealtimeManager`.
- **Dependency injection** uses explicit constructor injection wired in a single composition root (`bootstrap/dependency_injection.dart`) backed by **`get_it`** — no Riverpod and no `provider` package in application code.

### Design System Direction (Dark-First Social Product)
Instead of default Material surfaces or a WhatsApp clone:
- Build `AppTheme` on Material 3 with `ColorScheme.dark()` overridden by semantic design tokens (`AppColors`, `AppTypography`, `AppSpacing`, `AppRadii`, `AppGlows`, `AppMotion`).
- Layered obsidian/charcoal surfaces (`surfaceBase`, `surfaceElevated`, `surfaceGlass`) with restrained electric accent gradients and subtle radial glow halos reserved for active states, online rings, unread indicators, and message reaction bursts.
- Centralize all animations via `AppMotion` durations/curves and respect `MediaQuery.disableAnimationsOf(context)` and Android battery-saver/mid-range frame budgets (prefer `Transform`, `Opacity`, `AnimatedSwitcher`, `CustomPainter` on `RepaintBoundary` over heavy blur stacking).
- **Animations (Flutter-native only, no Rive):** Use Flutter-native animations (`AnimationController`, `AnimatedSwitcher`, `TweenAnimationBuilder`, `Hero`, `CustomPainter` + `RepaintBoundary`) for navigation, message insertion, typing dots, glow pulses, and reactions — zero third-party animation runtime bloat and predictable performance on mid-range Android devices.

---

## 2. Architecture Diagram & Dependency Flow

```mermaid
flowchart TB
    subgraph Presentation["Presentation Layer (features/*/presentation)"]
        UI["Screens & Widgets"]
        BL["Bloc / Cubit"]
        UI -->|"adds Events"| BL
        BL -->|"emits States"| UI
    end

    subgraph Domain["Domain Layer (features/*/domain)"]
        UC["Use Cases (non-trivial rules)"]
        RI["Repository Interfaces"]
        ENT["Entities & Value Objects"]
        UC --> RI
        RI --> ENT
    end

    subgraph Data["Data Layer (features/*/data)"]
        REPO["Repository Implementations"]
        LDS["Local Data Source (Drift)"]
        RDS["Remote Data Source"]
        MAP["DTOs & Mappers"]
        REPO --> LDS
        REPO --> RDS
        REPO --> MAP
    end

    subgraph Core["Core Infrastructure (core/*)"]
        RM["RequestManager"]
        Q["PriorityRequestQueue"]
        RE["RetryEngine"]
        DD["Deduplicator & Idempotency"]
        CM["ConnectivityMonitor + Reachability"]
        LOG["AppLogger & Metrics"]
        RTM["RealtimeManager"]
        DB[("Drift / SQLite")]
        SEC["SecureStorage"]
        SG["SupabaseGateway & Adapters"]
        EXT["External HTTP Adapter"]
    end

    subgraph Backend["Backend (Supabase & External)"]
        AUTH["Supabase Auth"]
        PG["PostgreSQL + RLS"]
        STG["Supabase Storage"]
        EF["Edge Functions"]
        RT["Supabase Realtime"]
        API["External REST APIs"]
    end

    BL --> UC
    BL --> RI
    BL -.->|"subscribes to streams"| RTM
    REPO -.->|implements| RI
    LDS --> DB
    RDS --> RM
    RM --> Q
    RM --> RE
    RM --> DD
    RM --> CM
    RM --> LOG
    RM --> SG
    RM --> EXT
    SG --> AUTH
    SG --> PG
    SG --> STG
    SG --> EF
    SG --> SEC
    RTM --> RT
    EXT --> API
```

### Hard Dependency Rules
| Layer | May depend on | Must NOT depend on |
|---|---|---|
| `presentation/` | `domain/`, `shared/`, `core/theme` tokens, `core/errors` (mapped messages), `flutter_bloc` / `bloc` | `data/`, `supabase_flutter`, `drift`, `dio`, other features' `data/` or `presentation/` internals |
| `domain/` | Pure Dart, `core/errors` (failure types), `shared/enums` | Flutter widgets, `flutter_bloc`, `data/`, `supabase_flutter`, `drift` |
| `data/` | `domain/`, `core/networking`, `core/database`, `core/storage`, `core/supabase` (only via adapters), `core/logging` | `presentation/`, widgets, other features' `data/` |
| `core/` | External SDKs, Dart/Flutter primitives | Any `features/*` module |
| Cross-feature | Public `domain/` entities/interfaces or `shared/` contracts via DI | Direct imports of another feature's `data/` or `presentation/` |

---

## 3. Proposed Folder Structure

This refines the baseline layout by removing empty ceremony folders and isolating `core/supabase/` explicitly so SDK imports are contained and lint-checkable.

```text
lib/
  main.dart

  bootstrap/
    app_bootstrap.dart           # Initializes bindings, logger, env, DB, Supabase, DI
    environment.dart             # Typed Environment (dev/staging/prod) from --dart-define-from-file
    dependency_injection.dart    # Composition root (get_it registrations for core + features)

  app/
    app.dart                     # MaterialApp.router, theme, l10n, global error boundary
    lifecycle/
      app_lifecycle_observer.dart # Foreground/background/resume -> Realtime & Queue hooks
    router/
      app_router.dart            # GoRouter config, auth/onboarding redirect, deep links
      app_routes.dart            # Typed route paths & names
    theme/
      app_theme.dart             # Dark-first ThemeData built on Material 3
      app_colors.dart            # Semantic color tokens, gradients, glow colors
      app_typography.dart        # Display, title, body, mono scales
      app_spacing.dart           # Spacing, radii, elevation, breakpoints
      app_motion.dart            # Standard durations & curves

  core/
    constants/
      app_constants.dart
      storage_keys.dart
    errors/
      app_failure.dart           # Sealed AppFailure hierarchy (domain-safe)
      error_mapper.dart          # Supabase/Postgrest/Storage/Auth/IO -> AppFailure
      failure_message_mapper.dart # AppFailure -> localized user-facing string
    logging/
      app_logger.dart            # Structured logger (debug/info/warning/error/critical)
      log_redactor.dart          # Strips tokens, passwords, message bodies
      crash_reporter.dart        # Interface + NoOp/Sentry implementation hook
      request_metrics.dart       # Lightweight in-memory metrics (latency, retries, queue depth)
    networking/
      request_manager/
        request_manager.dart         # Central orchestration gateway & contract
        request_models.dart          # RequestConfig, Priority, RetryConfig, Timeout, Metadata
        request_result.dart          # Sealed RequestResult<T> (Success / Failure / Cancelled)
        request_status.dart          # Lifecycle enum + events
        request_cancel_token.dart    # Cooperative cancellation token
        request_adapter.dart         # Adapter interface for operation categories
        deduplicator.dart            # In-flight request coalescing by dedupeKey
      request_queue/
        priority_request_queue.dart  # 4-lane priority FIFO scheduler + concurrency caps
        queue_persistence.dart       # Interface backed by Drift outbox table
        queue_diagnostics.dart       # Snapshot model for dev tools / logging
      retry/
        retry_engine.dart            # Exponential backoff + jitter + Retry-After
        retry_policy.dart            # Error classification & retryability rules
      connectivity/
        connectivity_monitor.dart    # connectivity_plus stream + real reachability probe
      adapters/
        supabase_db_adapter.dart
        supabase_auth_adapter.dart
        supabase_storage_adapter.dart
        supabase_edge_adapter.dart
        rest_http_adapter.dart       # Thin Dio wrapper for non-Supabase external APIs
    supabase/
      supabase_gateway.dart          # Single initialized wrapper over SupabaseClient
      supabase_config.dart           # URL, anon key (from env — never service-role)
      supabase_tables.dart           # Table/column/bucket/channel name constants
    realtime/
      realtime_manager.dart          # Separate long-lived subscription orchestrator
      realtime_channel_handle.dart   # Ref-counted handle per conversation/topic
      realtime_events.dart           # Typed message, presence, typing, receipt events
    database/
      app_database.dart              # Drift database, schema migrations, WAL setup
      tables/                        # Drift table definitions (added per phase)
      daos/                          # DAOs for messages, conversations, profiles, outbox
    storage/
      local_preferences.dart         # Typed wrapper for SharedPreferences (non-sensitive)
      secure_storage.dart            # FlutterSecureStorage (tokens, device key)
    sync/
      sync_engine.dart               # Outbox processor, reconnect replay, reconciliation
      conflict_resolver.dart         # Per-entity resolution rules
    utils/
      id_generator.dart              # UUIDv7/v4 client message & request IDs
      clock.dart                     # Injectable clock for deterministic tests
    widgets/
      error_view.dart
      loading_shimmer.dart
      connectivity_banner.dart

  shared/
    enums/
      message_status.dart            # sending, sent, delivered, read, failed
      conversation_type.dart         # direct, group
    models/
      paginated_result.dart          # Cursor-based pagination wrapper
    components/
      app_avatar.dart                # Expressive avatar with ring/glow/presence dot
      app_button.dart
      app_text_field.dart
      glass_surface.dart

  features/
    auth/
      data/
        datasources/
        models/
        repositories/
      domain/
        entities/
        repositories/
        usecases/
      presentation/
        bloc/
        screens/
        widgets/
    onboarding/                      # Added in Phase 4 (only layers needed)
    profile/                         # Added in Phase 4
    contacts/                        # Added in Phase 4
    conversations/                   # Added in Phase 4
    messaging/                       # Added in Phase 4–5 (includes application/ sync facade)
    groups/                          # Added after Phase 5
    media/                           # Added in Phase 4 (compression, upload via Storage adapter)
    notifications/                   # Added in Phase 6
    settings/                        # Added in Phase 4/6

  l10n/
    app_en.arb

test/
  unit/
    core/networking/
    core/sync/
    features/
  widget/
  integration/
  fixtures/
  mocks/

supabase/
  config.toml
  migrations/
    0001_initial_schema.sql
    0002_rls_policies.sql
    0003_storage_and_realtime.sql
  functions/
    _shared/
    register-device/
    send-push-notification/
    delete-account/
  seed.sql
```

> **Pragmatism rule:** Directories under `features/` are created only when their phase begins, and simple features (e.g., `settings` or `onboarding`) omit `usecases/` when a repository call is sufficient.

---

## 4. Core Infrastructure Modules

| Module | Responsibility |
|---|---|
| `bootstrap/environment.dart` | Reads `APP_ENV`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `API_BASE_URL` via `String.fromEnvironment` (`--dart-define-from-file`). Fails fast at startup if required keys are missing. |
| `core/errors/` | Defines sealed `AppFailure` hierarchy and centralized `ErrorMapper` converting `PostgrestException`, `AuthException`, `StorageException`, `FunctionsException`, `DioException`, `TimeoutException`, and `SocketException` into typed failures. |
| `core/logging/` | Structured `AppLogger` with levels, redaction pipeline, `RequestMetrics`, and pluggable `CrashReporter` sink. |
| `core/networking/` | Houses `RequestManager`, `PriorityRequestQueue`, `RetryEngine`, `Deduplicator`, `ConnectivityMonitor`, and operation-specific adapters. |
| `core/supabase/` | Single place allowed to import `package:supabase_flutter`. Exposes `SupabaseGateway` for adapters, `RealtimeManager`, and auth-state stream. |
| `core/realtime/` | Dedicated lifecycle manager for long-lived Supabase Realtime channels (messages, inbox, typing, presence, read receipts). |
| `core/database/` | Drift SQLite database with WAL mode, typed DAOs, cached read models, and durable outbox table. |
| `core/storage/` | Splits non-sensitive flags (`SharedPreferences`) from sensitive material (`FlutterSecureStorage`). |
| `core/sync/` | Coordinates outbox draining on reconnect, optimistic-to-server message reconciliation, and entity-specific conflict resolution. |

---

## 5. Central Request Manager Design

### 5.1 Why Adapters (Not Forced HTTP)
The Supabase Flutter SDK runs Auth, PostgREST, Storage uploads, and Edge Functions through different client APIs (and WebSockets for Realtime). Rather than forcing every call through a fake Dio interceptor, `RequestManager` owns **orchestration** (priority, queue, concurrency, deduplication, timeout, retry, auth-refresh-once, cancellation, connectivity, logging, metrics), while thin **`RequestAdapter`** implementations execute the underlying SDK call.

**Realtime subscriptions are explicitly excluded** from `RequestManager` because they are long-lived streams, not request-response operations; they belong to `RealtimeManager`.

### 5.2 Class Responsibilities
- **`RequestManager`**: Public gateway used by all remote data sources. Validates metadata, assigns `requestId`, handles deduplication, enqueues work, manages single-flight token refresh on `401`, emits metrics, and always returns `RequestResult<T>`.
- **`PriorityRequestQueue`**: 4-lane priority scheduler with per-lane FIFO ordering, configurable global and per-lane concurrency limits, pause/resume (e.g., offline), cancellation, and diagnostics snapshots.
- **`RetryEngine`**: Evaluates `RetryPolicy` against mapped `AppFailure`, computes exponential backoff with jitter or respects `Retry-After`, enforces max attempts and max total retry duration.
- **`Deduplicator`**: Tracks active in-flight calls keyed by `dedupeKey`. Read operations sharing a key coalesce onto the same `Future<RequestResult<T>>`. Write operations use `idempotencyKey` (preserved across retries) rather than coalescing silently unless explicitly opted in.
- **`ConnectivityMonitor`**: Combines `connectivity_plus` OS interface events with a lightweight reachability check (debounced HTTPS/health probe) so captive portals or dead Wi-Fi aren't mistaken for real backend reachability.
- **`SessionCoordinator`**: Handles single-flight Supabase session refresh (`refreshSession()`) so 10 concurrent `401` responses trigger exactly **one** refresh, then replay or expire cleanly.

### 5.3 Request Lifecycle

```mermaid
stateDiagram-v2
    [*] --> Created
    Created --> Deduplicated: Matching in-flight read key
    Created --> Persisted: persistIfOffline & offline
    Created --> Queued: Enqueued by priority
    Persisted --> Queued: Reachability restored
    Queued --> Cancelled: CancelToken triggered
    Queued --> Running: Slot available
    Running --> Cancelled: CancelToken triggered
    Running --> Succeeded: Adapter returns value
    Running --> AuthRefreshing: 401 & refresh allowed once
    AuthRefreshing --> Running: Refresh succeeded
    AuthRefreshing --> Failed: Refresh failed (session expired)
    Running --> RetryScheduled: Retryable failure & budget left
    RetryScheduled --> Queued: Backoff timer elapsed
    RetryScheduled --> Cancelled: CancelToken triggered
    Running --> Failed: Non-retryable or budget exhausted
    Deduplicated --> [*]
    Succeeded --> [*]
    Failed --> [*]
    Cancelled --> [*]
```

### 5.4 Queue Execution Algorithm
1. Maintain four `Queue<QueuedTask>` buckets: `critical` (0), `high` (1), `normal` (2), `low` (3).
2. Enforce configurable concurrency:
   - Global max in-flight: e.g., `6` (keeps sockets healthy on mobile).
   - Reserved capacity: `critical` always gets a slot even if global cap is reached (up to `global + 1` emergency slot); `low` may consume at most `2` slots so background sync never starves user actions.
3. On enqueue or task completion, `_drain()`:
   - While `_running.length < maxConcurrent` (or a `critical` task can use the emergency slot), pick the head of the highest non-empty non-paused lane.
   - Skip cancelled tasks immediately (mark `RequestStatus.cancelled`).
   - If the device is offline and `requiresConnectivity` is true:
     - If `persistWhenOffline` is true, persist to Drift outbox and complete with a typed queued status (not an error toast).
     - Otherwise fail fast with `NetworkFailure.offline()`.
   - Start execution inside `Future.timeout(config.timeout)` linked to `cancelToken`.
4. **Pause / resume:** `low` and `normal` lanes pause automatically when offline or app is backgrounded; `critical` and `high` remain active for user-triggered actions and auth refresh.
5. **Cancellation:** Calling `cancelToken.cancel()` removes queued tasks immediately, cancels pending backoff timers, aborts underlying Dio/adapter tokens where supported, and ignores late results (so state isn't mutated post-cancel). Note: for Supabase PostgREST futures that lack native abort, cancellation stops further retries and drops the result before delivery to the caller.

### 5.5 Core Dart Abstractions (Design Reference)

```dart
import 'dart:async';

enum RequestPriority { critical, high, normal, low }

enum RequestOperationType {
  supabaseDb,
  supabaseAuth,
  supabaseStorage,
  supabaseEdgeFunction,
  externalRest,
}

enum RequestStatus {
  created,
  queued,
  running,
  retryScheduled,
  authRefreshing,
  succeeded,
  failed,
  cancelled,
}

final class RetryConfig {
  const RetryConfig({
    this.maxAttempts = 3,
    this.initialDelay = const Duration(milliseconds: 400),
    this.maxDelay = const Duration(seconds: 20),
    this.maxTotalDuration = const Duration(seconds: 60),
    this.multiplier = 2.0,
    this.jitterFactor = 0.25,
    this.retryOnTimeout = true,
  });

  const RetryConfig.none() : this(maxAttempts: 1);

  final int maxAttempts;
  final Duration initialDelay;
  final Duration maxDelay;
  final Duration maxTotalDuration;
  final double multiplier;
  final double jitterFactor;
  final bool retryOnTimeout;
}

final class RequestMetadata {
  const RequestMetadata({
    required this.operationName,
    required this.operationType,
    this.dedupeKey,
    this.idempotencyKey,
    this.featureTag,
    this.persistWhenOffline = false,
    this.allowAuthRefresh = true,
    this.tags = const <String, String>{},
  });

  /// Safe, non-PII label e.g. 'messaging.sendMessage'
  final String operationName;
  final RequestOperationType operationType;

  /// Used to coalesce duplicate in-flight reads
  final String? dedupeKey;

  /// Preserved across retries & offline replays for writes
  final String? idempotencyKey;

  final String? featureTag;
  final bool persistWhenOffline;
  final bool allowAuthRefresh;
  final Map<String, String> tags;
}

final class RequestConfig {
  const RequestConfig({
    this.priority = RequestPriority.normal,
    this.timeout = const Duration(seconds: 15),
    this.retry = const RetryConfig(),
    this.requiresConnectivity = true,
    this.coalesceInFlight = false,
  });

  final RequestPriority priority;
  final Duration timeout;
  final RetryConfig retry;
  final bool requiresConnectivity;
  final bool coalesceInFlight;
}

final class RequestCancelToken {
  bool _isCancelled = false;
  final List<void Function()> _listeners = <void Function()>[];

  bool get isCancelled => _isCancelled;

  void onCancel(void Function() listener) {
    if (_isCancelled) {
      listener();
    } else {
      _listeners.add(listener);
    }
  }

  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    for (final listener in List<void Function()>.of(_listeners)) {
      listener();
    }
    _listeners.clear();
  }
}

/// Sealed result returned across the entire RequestManager boundary.
sealed class RequestResult<T> {
  const RequestResult({required this.requestId, required this.duration});
  final String requestId;
  final Duration duration;
}

final class RequestSuccess<T> extends RequestResult<T> {
  const RequestSuccess({
    required this.data,
    required super.requestId,
    required super.duration,
    this.attempts = 1,
    this.fromCache = false,
  });

  final T data;
  final int attempts;
  final bool fromCache;
}

final class RequestFailure<T> extends RequestResult<T> {
  const RequestFailure({
    required this.failure,
    required super.requestId,
    required super.duration,
    this.attempts = 1,
    this.queuedOffline = false,
  });

  final AppFailure failure;
  final int attempts;
  final bool queuedOffline;
}

final class RequestCancelled<T> extends RequestResult<T> {
  const RequestCancelled({
    required super.requestId,
    required super.duration,
  });
}

/// Implemented by SupabaseDbAdapter, SupabaseAuthAdapter,
/// SupabaseStorageAdapter, SupabaseEdgeAdapter, RestHttpAdapter.
abstract interface class RequestExecutionContext {
  String get requestId;
  RequestMetadata get metadata;
  RequestCancelToken get cancelToken;
  int get attempt;
}

abstract interface class RequestManager {
  Future<RequestResult<T>> execute<T>({
    required RequestMetadata metadata,
    required Future<T> Function(RequestExecutionContext ctx) task,
    RequestConfig config = const RequestConfig(),
    RequestCancelToken? cancelToken,
  });

  void pauseLowPriority();
  void resumeLowPriority();
  QueueDiagnostics get diagnostics;
}
```

> Notice the data source passes a typed `task(ctx)` closure using the adapter injected into the data source — never returning `dynamic`, never exposing raw SDK exceptions past `RequestManager`.

---

## 6. Request Queue, Retry & Idempotency Strategy

### Priority Mapping
| Priority | Examples | Concurrency Behavior |
|---|---|---|
| `critical` | Sign-in, token refresh, logout, session restore, device deregistration | Never starved; gets emergency slot above normal cap |
| `high` | Send message, edit/delete message, react, create conversation, send media | Scheduled immediately ahead of normal/low |
| `normal` | Load profile, fetch conversation list, fetch message history, search users | Standard FIFO within lane |
| `low` | Background sync, presence heartbeat, mark-delivered batch, metrics flush | Capped at 2 concurrent slots; paused offline/background |

### Retry Decision Table
| Condition | Retry? | Strategy |
|---|---|---|
| Offline / DNS failure | Defer | If `persistWhenOffline`, store in Drift outbox; resume on reachability |
| HTTP `429` Too Many Requests | Yes | Respect `Retry-After` header (clamped to `maxDelay`), else exponential backoff |
| HTTP `500`–`504` / transient DB error | Yes | Exponential backoff + full/bounded jitter: `min(maxDelay, initial * mult^(n-1)) * (1 ± jitter)` |
| Network timeout on **read** | Yes | Backoff retry if `retryOnTimeout` |
| Network timeout on **write** | Only if idempotent | Safe only when `idempotencyKey` / `client_message_id` is enforced server-side |
| HTTP `401` Unauthorized | Refresh once | Single-flight `refreshSession()`; replay once if valid, else emit `AuthFailure.sessionExpired` |
| HTTP `400`, `403`, `404`, `422` | No | Surface typed domain failure immediately |
| Validation / RLS rejection | No | Never retry |
| Cancelled | No | Return `RequestCancelled` immediately |

### Idempotency for Messaging
1. Client generates a UUID (preferably UUIDv7 for time-sortability) as `client_message_id` **before** UI insertion or enqueueing.
2. Same `client_message_id` is stored in Drift and reused across every retry and offline replay.
3. PostgreSQL enforces `UNIQUE (conversation_id, sender_id, client_message_id)`.
4. Inserts use upsert/conflict-safe semantics (`ON CONFLICT (conversation_id, sender_id, client_message_id) DO NOTHING` followed by returning the canonical row via RPC or upsert), so a timeout-after-server-commit reconciles cleanly with zero duplicate rows.

### Persistence Strategy
- Only **eligible idempotent mutations** are persisted to the Drift `outbox_operations` table (e.g., send/edit/delete message, reaction toggle, read cursor advance, settings update).
- Ephemeral reads, typing indicators, presence pings, and sensitive auth credentials are **never** persisted to the outbox.
- Media uploads persist the local file path + upload state separately so interrupted uploads can retry cleanly without duplicating already-uploaded objects (keyed by deterministic storage path `{conversation_id}/{client_message_id}/{file_name}`).

---

## 7. Offline-First & Synchronisation Strategy

### Local Database Choice: **Drift (SQLite)** over Isar
| Factor | Drift (SQLite) | Isar |
|---|---|---|
| Relational queries (messages ↔ members ↔ reactions) | Excellent (SQL joins, window queries, indexes) | Limited; manual links |
| Transactions & atomic outbox writes | True ACID SQLite transactions | Supported |
| Maintenance & Flutter 3.41 / Dart 3.11 compatibility | Actively maintained, first-class analyzer/build | Stagnant community fork situation |
| Multi-platform (Android, iOS, Web/WASM) | First-class | Historically fragile on Web |
| Schema migrations | Explicit, testable, versioned | Auto-migrations less controllable |

**Decision:** Use **Drift** with WAL mode enabled.

### Optimistic Messaging Flow
1. User taps Send → generate `client_message_id` + local timestamp.
2. Inside one Drift transaction: insert row into `local_messages` with `status = sending`, update `local_conversations.last_message_preview`, and insert job into `outbox_operations`.
3. UI updates immediately via Drift reactive `watch()` stream — zero jank, works offline.
4. `SyncEngine` submits the outbox job through `RequestManager` (`priority: high`, `idempotencyKey: client_message_id`).
5. On confirmation: update `local_messages` with server `id`, `server_created_at`, and `status = sent`; delete the outbox row.
6. On permanent failure (non-retryable or max retries exceeded): mark `status = failed`, store safe error code, allow user one-tap **Retry** or **Delete**.
7. On reconnect: `ConnectivityMonitor` verifies real reachability → `SyncEngine` drains `outbox_operations` in causal FIFO order (per conversation) → then fetches incremental delta updates (`created_at > last_synced_at`) to catch missed events while offline.

### Entity-Specific Conflict Resolution
- **Messages:** Immutable content after creation (except explicit `edited_at` updates & `deleted_at` soft-deletes). Server `id` & `created_at` are authoritative on reconciliation; deduplicate by `client_message_id`.
- **Profiles & Group Metadata:** Server-authoritative with `updated_at` check; optimistic local edits revert on server rejection.
- **Conversation Metadata (pinned, muted, archived):** Per-field server timestamps or explicit action timestamps (not blind full-row overwrite).
- **Read Receipts / Watermarks:** **Monotonic forward-only** — `last_read_at` / `last_read_seq` can only move forward (`GREATEST(existing, incoming)`), never regress on out-of-order packets.
- **Reactions:** Idempotent set semantics keyed by `(message_id, user_id, emoji)` with explicit add/remove tombstones.

---

## 8. Supabase Integration Architecture

- **`SupabaseGateway`** is initialized once in `bootstrap/app_bootstrap.dart` using `Env.supabaseUrl` and `Env.supabaseAnonKey`.
- **Never** embed the `service_role` key in the Flutter client.
- **Never** import `supabase_flutter` outside `core/supabase/`, `core/networking/adapters/`, and `core/realtime/`. Enforce this with a custom check or review rule in CI.
- **Environment configuration:** Single `prod` environment for now (`env/prod.json`, git-ignored, copied from `env/prod.example.json`) passed via `--dart-define-from-file=env/prod.json`. Additional environments (`staging`/`dev`) can be added later without changing consumers.
- **Auth storage:** Override Supabase's default local storage adapter with a `FlutterSecureStorage`-backed `LocalStorage` so session tokens are encrypted at rest on Android (Keystore-backed).
- **Storage buckets:**
  - `avatars` — public read (or signed URLs), authenticated owner write (`{user_id}/*`), size & MIME type restrictions.
  - `chat-media` — **private bucket**; read/write strictly gated by conversation membership RLS; served via short-lived signed URLs cached locally with `cached_network_image`.
- **Edge Functions** (privileged/server-only workflows):
  - `send-push-notification`: Triggered by DB webhook / server event to dispatch FCM messages using server secrets.
  - `register-device`: Safely registers/rotates FCM tokens.
  - `delete-account`: Handles cascading cleanup and `auth.admin.deleteUser()`.

---

## 9. Initial PostgreSQL Database Schema

### Entity-Relationship Diagram

```mermaid
erDiagram
    profiles ||--|| user_settings : has
    profiles ||--o| user_presence : reports
    profiles ||--o{ user_devices : registers
    profiles ||--o{ user_contacts : maintains
    profiles ||--o{ user_blocks : blocks
    profiles ||--o{ conversation_members : joins
    profiles ||--o{ notifications : receives
    conversations ||--o{ conversation_members : contains
    conversations ||--o{ messages : stores
    messages ||--o{ message_attachments : attaches
    messages ||--o{ message_reactions : has
    messages ||--o{ message_read_receipts : tracks
    profiles ||--o{ messages : sends
    profiles ||--o{ message_reactions : reacts
    profiles ||--o{ message_read_receipts : reads

    profiles {
        uuid id PK "FK -> auth.users.id"
        citext username UK
        text display_name
        text bio
        text avatar_url
        timestamptz created_at
        timestamptz updated_at
        timestamptz deleted_at
    }
    user_settings {
        uuid user_id PK "FK -> profiles.id"
        boolean read_receipts_enabled
        boolean typing_indicators_enabled
        boolean online_status_visible
        boolean push_enabled
        text theme_accent
        timestamptz updated_at
    }
    user_devices {
        uuid id PK
        uuid user_id FK
        text platform "android|ios|web"
        text push_token UK
        text device_name
        timestamptz last_active_at
        timestamptz revoked_at
    }
    user_contacts {
        uuid owner_id PK,FK
        uuid contact_id PK,FK
        text nickname
        text status "pending|accepted"
        timestamptz created_at
    }
    user_blocks {
        uuid blocker_id PK,FK
        uuid blocked_id PK,FK
        timestamptz created_at
    }
    user_presence {
        uuid user_id PK,FK
        text status "online|away|offline"
        timestamptz last_seen_at
        timestamptz updated_at
    }
    conversations {
        uuid id PK
        text type "direct|group"
        text title
        text description
        text avatar_url
        uuid created_by FK
        text direct_key UK "sorted user pair for 1:1"
        uuid last_message_id
        timestamptz last_message_at
        timestamptz created_at
        timestamptz updated_at
        timestamptz archived_at
    }
    conversation_members {
        uuid conversation_id PK,FK
        uuid user_id PK,FK
        text role "owner|admin|member"
        uuid last_read_message_id
        timestamptz last_read_at
        boolean is_muted
        boolean is_pinned
        timestamptz joined_at
        timestamptz left_at
    }
    messages {
        uuid id PK
        uuid conversation_id FK
        uuid sender_id FK
        uuid client_message_id "idempotency key"
        text type "text|image|video|audio|file|system"
        text body
        uuid reply_to_message_id FK
        jsonb metadata
        timestamptz created_at
        timestamptz edited_at
        timestamptz deleted_at
    }
    message_attachments {
        uuid id PK
        uuid message_id FK
        uuid conversation_id FK "denormalized for fast RLS"
        text storage_path
        text mime_type
        bigint size_bytes
        int width
        int height
        int duration_ms
        text thumbnail_path
        timestamptz created_at
    }
    message_reactions {
        uuid message_id PK,FK
        uuid user_id PK,FK
        text emoji PK
        uuid conversation_id FK "denormalized for fast RLS"
        timestamptz created_at
    }
    message_read_receipts {
        uuid message_id PK,FK
        uuid user_id PK,FK
        uuid conversation_id FK "denormalized for fast RLS"
        timestamptz delivered_at
        timestamptz read_at
    }
    notifications {
        uuid id PK
        uuid recipient_id FK
        uuid actor_id FK
        text type "message|reaction|contact|group"
        jsonb payload
        timestamptz read_at
        timestamptz created_at
    }
```

### Critical Indexing, Scaling & Security Decisions
1. **Unique constraints & idempotency:**
   - `messages`: `UNIQUE (conversation_id, sender_id, client_message_id)` prevents duplicate writes across retries and offline replays.
   - `conversations`: `UNIQUE (direct_key)` where `direct_key` is `least(a,b) || ':' || greatest(a,b)` (nullable for groups) prevents duplicate 1:1 threads under concurrent taps.
2. **Cursor pagination indexes:**
   - `messages (conversation_id, created_at DESC, id DESC) WHERE deleted_at IS NULL` — stable keyset pagination without `OFFSET` drift.
   - `conversation_members (user_id, left_at, is_pinned DESC)` + `conversations (last_message_at DESC)` — fast inbox loading.
   - `notifications (recipient_id, created_at DESC) WHERE read_at IS NULL` — fast unread badge & feed.
3. **Read-receipt scaling note:** `conversation_members.last_read_message_id` / `last_read_at` handles group unread counts in **O(members)**, while `message_read_receipts` is kept for fine-grained 1:1 and small-group per-message delivery/read indicators (and can later be disabled above a configurable group-size threshold without schema changes).
4. **Denormalized `conversation_id` on child tables** (`message_attachments`, `message_reactions`, `message_read_receipts`) avoids expensive multi-table joins in RLS checks and Realtime filters.
5. **RLS recursion prevention:** Policies on `conversation_members`, `conversations`, and `messages` must **not** recursively query `conversation_members` directly. Use a `SECURITY DEFINER` helper function:
   ```sql
   create or replace function public.is_conversation_member(p_conversation_id uuid)
   returns boolean
   language sql
   security definer
   stable
   set search_path = ''
   as $$
     select exists (
       select 1
       from public.conversation_members cm
       where cm.conversation_id = p_conversation_id
         and cm.user_id = (select auth.uid())
         and cm.left_at is null
     );
   $$;
   ```
   Using `(select auth.uid())` allows Postgres to cache the UID per statement instead of re-evaluating per row.
6. **Soft deletion:** `messages.deleted_at` (with a trigger/view or client masking to "Message deleted") preserves reply chains and sync tombstones. `profiles.deleted_at` preserves message attribution while anonymizing removed accounts.
7. **Block enforcement:** Enforce `user_blocks` inside DB RPC/RLS for creating direct conversations and sending 1:1 messages — never trust client-side hiding alone.
8. **Realtime publication:** Publish only `messages`, `conversation_members`, `conversations`, `message_reactions`, `message_read_receipts`, and `notifications` (with `REPLICA IDENTITY DEFAULT` or `FULL` only where old-row deletes need filtering). Use **Supabase Broadcast & Presence** for typing indicators and ephemeral online state to avoid hammering PostgreSQL on every keystroke.

---

## 10. Authentication & Session Lifecycle Design

```mermaid
stateDiagram-v2
    [*] --> Initializing
    Initializing --> Unauthenticated: No stored session
    Initializing --> Refreshing: Stored session expired
    Initializing --> OnboardingRequired: Valid session, profile incomplete
    Initializing --> Authenticated: Valid session, profile complete
    Unauthenticated --> Authenticating: Email/Password or OTP/Magic Link
    Authenticating --> OnboardingRequired: First login / no username
    Authenticating --> Authenticated: Returning user
    Authenticating --> Unauthenticated: Invalid credentials
    Authenticated --> Refreshing: Token near expiry or 401
    Refreshing --> Authenticated: Single-flight refresh OK
    Refreshing --> Unauthenticated: Refresh failed -> clear caches & redirect
    Authenticated --> Unauthenticated: Explicit logout
```

- **Auth flows:** Support **Email + Password** and **Email OTP / Magic Link** (deep-linked via GoRouter).
- **Session persistence:** Supabase Auth session stored via `FlutterSecureStorage` adapter.
- **Single-flight refresh:** Managed centrally inside `SessionCoordinator` used by `RequestManager`. Concurrent `401` responses await the same refresh `Future`.
- **Logout / session expiry cleanup:**
  1. Best-effort deregister push token (`critical` priority).
  2. Tear down all `RealtimeManager` channels.
  3. Clear Drift user-scoped tables and pending outbox (prompting the user on explicit logout if unsent messages exist).
  4. Clear `FlutterSecureStorage` tokens.
  5. GoRouter automatically redirects to `/auth` via `refreshListenable` bound to `AuthBloc.stream`.
- **Protected routing:** GoRouter redirect checks `authState` + `onboardingCompleted` for every route including cold-start deep links (`/conversations/:id`). Invalid deep links fall back cleanly after login.

---

## 11. Realtime Architecture (`RealtimeManager`)

`RealtimeManager` is intentionally **decoupled** from `RequestManager`:

- **Channel topology (never one global channel for every chat, never duplicate channels):**
  1. `user:{userId}:inbox` — active while app is foregrounded. Listens to `conversations` / `conversation_members` / `notifications` updates for the user.
  2. `conversation:{conversationId}` — **ref-counted** (`acquire(id)` / `release(id)`). Opened only when the conversation screen is active; disposed when ref count hits `0` (with a short ~5s grace period to handle rapid back-and-forth navigation).
     - Postgres Changes: `messages`, `message_reactions`, `message_read_receipts` filtered by `conversation_id=eq.{id}`.
     - Broadcast: ephemeral `typing` events (throttled client-side to 1 event / 2s, auto-expire after 4s).
  3. `presence:global` (or scoped to visible contacts/active chats) — ephemeral online/away status via Supabase Presence, persisted to `user_presence` only on low-frequency transitions.
- **Reconnection & gap recovery:** On WebSocket reconnect (`SUBSCRIBED` after `CHANNEL_ERROR`/`TIMED_OUT`), `RealtimeManager` emits a `reconnected` signal to `SyncEngine`, which runs an incremental catch-up query (`created_at > last_synced_at`) so no messages sent during the drop are missed.
- **App lifecycle integration (`AppLifecycleObserver`):**
  - `resumed`: Re-verify connectivity, re-subscribe active channels, trigger delta sync & outbox drain.
  - `paused` / `detached`: Pause `low` request queue lane, release non-essential Presence/typing channels after brief grace window (push notifications cover backgrounded state).

---

## 12. Error Handling, Logging & Observability

### Sealed Error Hierarchy (`core/errors/app_failure.dart`)
- `NetworkFailure` (`offline`, `timeout`, `serverUnreachable`)
- `AuthFailure` (`invalidCredentials`, `sessionExpired`, `unauthorized`, `forbidden`)
- `ValidationFailure` (field errors map)
- `RateLimitFailure` (`retryAfter`)
- `ConflictFailure` (duplicate/stale write)
- `NotFoundFailure`
- `ServerFailure` (`statusCode`, `code`)
- `StorageFailure` (`quotaExceeded`, `uploadFailed`)
- `UnexpectedFailure` (`diagnosticCode`)

Presentation maps `AppFailure` → localized user-safe message in `failure_message_mapper.dart`. Technical stack traces and raw Postgres errors are **never** shown to users.

### Logging & Redaction
- Levels: `debug`, `info`, `warning`, `error`, `critical`.
- Every log from `RequestManager` attaches `requestId`, `operationName`, `operationType`, `priority`, `attempt`, `durationMs`, `queueDepth`, and `status`.
- **`LogRedactor`** automatically masks keys matching `password`, `token`, `authorization`, `apikey`, `cookie`, `secret`, `body` (message content), and `push_token` before writing to console or crash reporter.
- **Crash reporting:** Abstract `CrashReporter` interface plugged into Sentry (recommended for Flutter + Dart symbols + breadcrumbs + Android NDK) or Firebase Crashlytics in Phase 6. Attach sanitized request breadcrumbs without PII.

---

## 13. Testing Strategy

| Layer | Scope | Approach |
|---|---|---|
| **Unit** | `RequestManager`, `PriorityRequestQueue`, `RetryEngine`, `Deduplicator`, `ConflictResolver`, `ErrorMapper`, `SyncEngine`, repositories, use cases | Injectable `Clock`, fake `Random` for jitter, fake `RequestAdapter`, fake `ConnectivityMonitor`, Drift in-memory SQLite (`NativeDatabase.memory()`). **Zero live network calls.** |
| **Widget** | Auth screens, inbox list, chat screen, message bubbles across all 5 states (`sending`, `sent`, `delivered`, `read`, `failed`), loading/empty/error views | `BlocProvider.value` with `MockBloc` / `MockCubit` (`bloc_test` + `mocktail`); golden/layout checks on narrow & tablet breakpoints |
| **Integration** | Auth + session refresh, send message happy path, offline queue + reconnect replay, duplicate prevention, realtime merge + gap recovery | `integration_test` package with mocked/local Supabase CLI (`supabase start`) in CI |

**State Management Conventions (BLoC-only, no Riverpod / no Provider):**
- **`Bloc`** (with `bloc_concurrency` event transformers): event-driven features with concurrency or async side effects:
  - `AuthBloc` (singleton at app root): `droppable()` on sign-in/refresh, owns session state & drives GoRouter redirects.
  - `MessagingBloc` (scoped per open chat): `sequential()` on send queue actions, `restartable()` on pagination/search, subscribes to Drift `watch()` + `RealtimeManager` streams via `emit.forEach(...)` / `StreamSubscription` disposed in `close()`.
  - `ConversationsBloc`, `ContactsBloc`, `NotificationsBloc`: stream-backed via Drift `watch()` + request triggers.
- **`Cubit`**: simple synchronous or straightforward state (theme accent toggle, composer draft, onboarding stepper, settings toggles).
- **Event & State modeling:** Sealed Dart 3 classes (or `@freezed` unions) with immutable value equality (`Equatable` or `freezed`). Represent loading/data/empty/error states explicitly — avoid ambiguous boolean flags like `isLoading` + `hasError` + `data`.
- **Rebuild control:** Use `BlocBuilder` with `buildWhen`, `BlocSelector` for fine-grained slices (e.g., individual message status indicator), and `BlocListener` strictly for one-shot side effects (navigation, snackbars).
- **Dependency injection:** Register repositories, use cases, adapters, `RequestManager`, `RealtimeManager`, and `AppDatabase` in `bootstrap/dependency_injection.dart` via `get_it` (with factory registrations for screen-scoped `Bloc`/`Cubit` instances). Avoid `RepositoryProvider` / `Provider` widgets to keep DI strictly independent of `package:provider`.
- **No `BuildContext` business logic:** Never access `get_it` inside deep leaf widgets — instantiate/provide the `Bloc` at the route boundary and pass events/states down.
- **No Supabase leaks:** Never pass Supabase models or `PostgrestMap` into any `Bloc` state or widget.

---

## 14. Recommended Package Dependencies

*(Exact compatible patch versions will be resolved against Flutter `3.41.6` / Dart `3.11.4` when added per phase.)*

| Purpose | Package | Rationale |
|---|---|---|
| State Management | `bloc`, `flutter_bloc`, `bloc_concurrency`, `equatable` | Event-driven BLoC/Cubit architecture with concurrency transformers (`droppable`, `sequential`, `restartable`) — **no Riverpod** |
| Dependency Injection | `get_it` | Service locator / composition root independent of `package:provider` (explicit constructor injection into all BLoCs, repos, and services) |
| Navigation | `go_router` | Declarative routing, auth redirects (`refreshListenable` wrapping `AuthBloc.stream`), deep links |
| Backend | `supabase_flutter` | Official Auth, PostgREST, Storage, Edge Functions, Realtime |
| External HTTP | `dio` | Only for non-Supabase external APIs via `RestHttpAdapter` |
| Local DB | `drift`, `drift_flutter` (+ `drift_dev`, `build_runner`) | Relational SQLite, WAL, reactive streams, Web/iOS/Android |
| Secure storage | `flutter_secure_storage` | Encrypted token storage (Android Keystore) |
| Preferences | `shared_preferences` | Non-sensitive UI/settings flags |
| Connectivity | `connectivity_plus` | OS network change stream (paired with active reachability probe) |
| Models / JSON | `freezed`, `freezed_annotation`, `json_serializable`, `json_annotation` | Immutable value equality, `copyWith`, typed JSON serialization |
| IDs | `uuid` | Client-side `client_message_id` and `requestId` (UUIDv7) |
| Media & images | `cached_network_image`, `image_picker`, `flutter_image_compress` | Disk/memory caching, picking, pre-upload compression |
| Notifications | `firebase_core`, `firebase_messaging`, `flutter_local_notifications` | Android/iOS push + foreground heads-up notifications (Phase 6) |
| Logging / Errors | `logger` (or thin custom sink), `sentry_flutter` (Phase 6) | Structured dev logs + production crash/performance reporting |
| Localization | `flutter_localizations`, `intl` | Built-in ARB workflow |
| Testing | `mocktail`, `bloc_test` | Clean mocking + deterministic BLoC state transition tests without codegen overhead |
| Animations | Flutter-native only | `AnimationController`, `AnimatedSwitcher`, `Hero`, `CustomPainter` — **no Rive** |

*Intentionally excluded:* `flutter_riverpod`, `riverpod`, `provider` (used directly), `rive`, `isar`, `hive`. *(Note: `flutter_bloc` internally wraps `InheritedWidget`/`provider` for widget-tree scoping of `BlocProvider`, which is standard; app code never imports `package:provider` or uses `RepositoryProvider`.)*
*Intentionally deferred:* background `workmanager` (evaluate only if large offline media uploads need OS-scheduled background retries in Phase 5/6).

---

## 15. Implementation Roadmap

### Phase 1 — Foundation
- Folder skeleton (only Phase 1 files), strict `analysis_options.yaml`, `env/` template + `Environment`.
- Dark-first design system (`app/theme/`), shared base components (`AppButton`, `AppTextField`, `AppAvatar`).
- `AppLogger`, `LogRedactor`, `AppFailure`, `ErrorMapper`, `failure_message_mapper`.
- Root `get_it` composition root (`dependency_injection.dart`), `AppBlocObserver` (wired to `AppLogger`), `AppLifecycleObserver`, `GoRouter` skeleton with placeholder auth/home routes.
- **Exit criteria:** `flutter analyze`, `dart format`, and unit tests for env/error/redactor pass; dark theme renders on Android device.

### Phase 2 — Networking Infrastructure
- `RequestManager`, `RequestConfig`/`Metadata`/`Result`/`CancelToken`, `PriorityRequestQueue`, `RetryEngine`, `Deduplicator`, `ConnectivityMonitor` (with reachability probe), `RequestMetrics`, `RestHttpAdapter`.
- Comprehensive unit tests covering priority ordering, concurrency caps, emergency `critical` slot, deduplication, backoff + jitter, `Retry-After`, cancellation, and offline deferral.
- **Exit criteria:** All networking unit tests pass with deterministic `Clock` and fake adapters.

### Phase 3 — Backend Foundation
- `supabase/` project config, SQL migrations (`0001_initial_schema.sql`, `0002_rls_policies.sql`, `0003_storage_and_realtime.sql`), `seed.sql`.
- `SupabaseGateway`, `FlutterSecureStorage` session adapter, `SessionCoordinator`, Supabase adapters (`DB`, `Auth`, `Storage`, `Edge`).
- `auth` feature (email/password + OTP/magic link, logout, protected routing, session expiry handling).
- Edge Functions scaffolding (`register-device`, `send-push-notification`, `delete-account`).
- **Exit criteria:** Auth flow works end-to-end; RLS verified against unauthorized cross-user queries; `401` single-flight refresh tested.

### Phase 4 — Core Social Application
- Drift database schema (`local_profiles`, `local_conversations`, `local_messages`, `outbox_operations`).
- `onboarding`, `profile`, `contacts`, `conversations`, `messaging` (1:1 text + media attachments + reactions), `media` (compression + signed URL caching), basic `settings`.
- **Exit criteria:** Users can sign up, complete profile, find contacts, create 1:1 chats, exchange text/media messages with optimistic UI and cursor pagination.

### Phase 5 — Realtime & Offline
- `RealtimeManager` (inbox channel, ref-counted active conversation channel, typing broadcast, presence, read receipts).
- `SyncEngine` & `ConflictResolver`: offline outbox draining, idempotent reconciliation, reconnect gap catch-up, retry/delete for failed messages.
- Widget & integration tests for offline queuing, reconnect sync, duplicate prevention, and realtime delivery.
- **Exit criteria:** Sending messages offline survives app restart, syncs once on reconnect without duplicates, and updates live across two devices.

### Phase 6 — Polish & Production Readiness
- Expressive **Flutter-native** animations & transitions (no Rive), frame-rate profiling on mid-range Android.
- Push notifications (`firebase_messaging`, `flutter_local_notifications`, `send-push-notification` Edge Function).
- `sentry_flutter` crash reporting & diagnostics wiring, accessibility audit (contrast, semantics, font scaling).
- Security review (RLS, storage policies, secret scan, deep-link validation), Android release signing/ProGuard/R8 config, full integration suite.
- **Exit criteria:** Release APK/AAB passes smoke & security checklist.

---

## Key Architectural Decisions for Your Approval

- **Decided:** State management is **BLoC/Cubit only** (`flutter_bloc`, `bloc`, `bloc_concurrency`) with **`get_it`** for DI (no Riverpod, no direct `provider`). Animations are **Flutter-native only** (no Rive).

Before generating Phase 1 files, please confirm:
1. **Local DB:** Approve **Drift (SQLite)** over Isar? *(Recommended)*
2. **Code generation:** Use `freezed` + `json_serializable` + `drift_dev` via `build_runner`, or prefer `equatable` + manual `copyWith`/`fromJson` for models (keeping `build_runner` only for Drift)?
3. **Auth flow for MVP:** Email + Password + Email OTP (or Magic Link), or phone OTP too?
4. **Background uploads:** Defer `workmanager` unless large offline media uploads require it?
5. **Existing project:** Keep package/application ID `yappp` / `com.apurva.yapp.yappp`?
