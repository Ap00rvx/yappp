# yappp — Production Release Checklist

## 1. Environment & Secrets
- [ ] `env/prod.json` contains valid `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, and `AUTH_REDIRECT_URL`.
- [ ] Confirm `env/prod.json` is gitignored and no `sb_secret_...` / `service_role` key exists anywhere in the repo.
- [ ] Build with `--dart-define-from-file=env/prod.json`.

## 2. Supabase Security
- [ ] Migrations `0001_initial_schema.sql`, `0002_rls_policies.sql`, and `0003_storage_and_realtime.sql` applied in order.
- [ ] **Confirm email** enabled under *Authentication → Providers → Email*.
- [ ] Redirect URL `com.apurva.yapp.yappp://login-callback` configured in *Authentication → URL Configuration*.
- [ ] Verify RLS blocks cross-user reads/writes on `messages`, `conversations`, `user_settings`, and private `chat-media` storage objects.
- [ ] Configure custom SMTP provider before opening to public users.

## 3. Android Release Build
- [ ] Create an upload keystore (never commit `.jks` or `key.properties`) and wire signing config in `android/app/build.gradle.kts`.
- [ ] Verify ProGuard/R8 rules in `android/app/proguard-rules.pro`.
- [ ] Build release AAB:
  ```powershell
  flutter build appbundle --release --dart-define-from-file=env/prod.json
  ```

## 4. Observability & Notifications
- [ ] Plug Sentry into `CrashReporter` (`lib/core/logging/crash_reporter.dart`).
- [ ] Add `google-services.json` and plug FCM into `NotificationService` (`lib/core/notifications/notification_service.dart`).
- [ ] Deploy Edge Functions (`register-device`, `send-push-notification`, `delete-account`).

## 5. Quality Gates
- [ ] `dart format --output=none --set-exit-if-changed lib test`
- [ ] `flutter analyze` (zero issues)
- [ ] `flutter test` (all unit & widget tests passing)
- [ ] Smoke test onboarding → sign-in → discover user → send/receive message → reconnect sync on a mid-range Android device.
