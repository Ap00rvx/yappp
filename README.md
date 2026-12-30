# yappp

A dark-first, expressive social messaging platform built with **Flutter**, **BLoC**, and **Supabase**.

> **Status:** All 6 foundation & platform phases complete. See [docs/architecture.md](docs/architecture.md) and [docs/release_checklist.md](docs/release_checklist.md).

## Tech Stack

- **Framework:** Flutter `3.41.x` / Dart `3.11.x` (Android-first, structured for iOS & Web)
- **State management:** BLoC / Cubit (`bloc`, `flutter_bloc`, `bloc_concurrency`, `equatable`) — *no Riverpod, no direct `provider`*
- **Dependency injection:** `get_it` (explicit composition root in `lib/bootstrap/dependency_injection.dart`)
- **Navigation:** `go_router`
- **Backend (Phase 3+):** Supabase (Auth, PostgreSQL + RLS, Storage, Edge Functions, Realtime)
- **Local DB (Phase 4+):** Drift (SQLite) for offline-first storage and outbox sync
- **Animations:** Flutter-native only (`AnimationController`, `AnimatedSwitcher`, `Hero`, `CustomPainter`)

## Architecture Highlights

- **Feature-First Clean Architecture** (`presentation` → `domain` → `data`, backed by `core` infrastructure).
- **Central `RequestManager` (Phase 2):** single orchestration gateway for request prioritization, FIFO queuing, retries with exponential backoff & jitter, deduplication, cancellation, connectivity awareness, and idempotency.
- **Dedicated `RealtimeManager` (Phase 5):** separate lifecycle manager for long-lived Supabase Realtime channels.
- **Dark-first design system:** obsidian layered surfaces with electric violet, cyan, and coral accents (`lib/app/theme/`).
- **Structured redacted logging:** `AppLogger` + `LogRedactor` + `AppBlocObserver` never log tokens, passwords, or message bodies.

## Project Structure (Current)

```text
lib/
  main.dart
  bootstrap/
    app_bootstrap.dart
    dependency_injection.dart
    environment.dart
  app/
    app.dart
    lifecycle/
    router/
    theme/
  core/
    constants/
    errors/
    logging/
    utils/
    widgets/
  shared/
    components/
    enums/
docs/
  architecture.md
env/
  prod.example.json
test/
  unit/
  widget/
```

## Getting Started

### 1. Prerequisites
- Flutter SDK `3.41.x`+
- Android SDK with API 36, build-tools `35.0.0`, NDK `28.2.13676358`, CMake `3.22.1`
- JDK 17

### 2. Environment Configuration
Currently only the `prod` environment is configured.

```powershell
Copy-Item env/prod.example.json env/prod.json
```

Fill in `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` in `env/prod.json`.

> **Security:** Never commit `env/prod.json` and never include a Supabase `service_role` key in the Flutter client.

### 3. Install & Run

```powershell
flutter pub get
flutter run --dart-define-from-file=env/prod.json
```

### 4. Quality Checks

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

## Roadmap

- [x] **Phase 1 — Foundation:** Project structure, lints, `prod` env config, dark-first theme, shared components, `AppLogger` + redaction, `AppFailure` hierarchy, `get_it` DI, `AppBlocObserver`, `GoRouter`, smoke & unit tests.
- [x] **Phase 2 — Networking infrastructure:** `RequestManager`, `PriorityRequestQueue`, `RetryEngine`, `Deduplicator`, `ConnectivityMonitor`, cancellation, metrics.
- [x] **Phase 3 — Backend foundation:** Supabase SQL migrations (`0001`–`0003`), RLS policies, Storage & Realtime publication, `SupabaseGateway`, secure session storage, Supabase adapters, `AuthBloc`, dark-first `AuthScreen`, GoRouter redirects, Android deep-link filter, Edge Function scaffolds.
- [x] **Phase 4 — Core social application:** Profile, contacts discovery, conversations, 1:1 messaging with optimistic UI & reactions, calm pill navigation shell (**Chat**, **Connect**, **You**).
- [x] **Phase 5 — Realtime & offline:** `RealtimeManager` (ref-counted channels, throttled typing broadcast, reconnect catch-up), `ConflictResolver`, `OutboxStore`, and `SyncEngine`.
- [x] **Phase 6 — Polish & production readiness:** Connectivity banner, Settings screen, `NotificationService` boundary, accessibility semantics, Android ProGuard rules, and [release checklist](docs/release_checklist.md).
