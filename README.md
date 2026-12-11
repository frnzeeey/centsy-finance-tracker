# Centsy

**Know your money. Own your future.**

Privacy-first, local-first personal finance for Android and Windows, built with Flutter.

- Product and technical documentation: [docs/](docs/README.md)
- Current progress: [docs/IMPLEMENTATION_STATUS.md](docs/IMPLEMENTATION_STATUS.md)

## Layout

- `lib/`: Flutter app (Android + Windows)
- `packages/centsy_engine/`: pure-Dart financial engine (money, ledger, calculations)
- `supabase/`: local backend for the optional accounts (Phase 5)
- `tool/check.ps1`: quality gate (format, analyze, tests, no-floating-point scan)

## Run checks

```powershell
powershell -ExecutionPolicy Bypass -File tool/check.ps1
```

## Optional accounts (local backend)

Builds without a backend have no account features and make no network
calls. To try sign-in against a local Supabase (needs Docker):

```powershell
npx supabase start          # prints the API URL and the anon key
flutter run --dart-define=CENTSY_SUPABASE_URL=http://127.0.0.1:54321 `
            --dart-define=CENTSY_SUPABASE_ANON_KEY=<anon key>
```

Then open Settings → Account. On the Android emulator use
`http://10.0.2.2:54321` instead (the debug build allows plain http to
that address only). Sign-in codes arrive in the local mail catcher at
http://127.0.0.1:54324.
Server tests: `npx supabase test db` runs the database tests in
`supabase/tests/` (sync rules, M5.2). `flutter test --tags cloud` with
`CENTSY_SUPABASE_URL` and `CENTSY_SUPABASE_ANON_KEY` set runs sign-in and
sync through the API (see docs/TESTING_STRATEGY.md section 5). After
pulling new migrations, apply them with `npx supabase migration up`.

## Releasing (Android)

Security settings a store build needs (docs/SECURITY_REQUIREMENTS.md §3,
ADR-063):

1. Put the upload keystore outside the repo and describe it in
   `android/key.properties` (git-ignored; the fields are listed in
   `android/app/build.gradle.kts`). Without it the build is signed with
   the debug key and Google Play refuses it.
2. Build with obfuscation and the production backend:

```powershell
flutter build appbundle --release --obfuscate `
  --split-debug-info=build/symbols `
  --dart-define=CENTSY_SUPABASE_URL=https://<project>.supabase.co `
  --dart-define=CENTSY_SUPABASE_ANON_KEY=<anon key> `
  --dart-define=CENTSY_ENTITLEMENT_KEYS=prod-2026-12:S4NZSLKIIdEop4oanrgoxVGRMJn7CcdcwJaDNfQuN9k `
  --dart-define=CENTSY_ENFORCE_LIMITS=true
```

A release build refuses a plain `http` backend. `build/symbols` is needed
to read stack traces later; keep it with the release, not in git. The
entitlement key is the production public key only, never the local
development key from `tool/entitlement_dev_key.dart`. The one above is the
production key's public half (`prod-2026-12`), made by
`tool/entitlement_production_key.dart`; the private half is in
`%USERPROFILE%\keys\centsy-entitlement-production.env`, outside the repo,
and goes to the hosted project with
`npx supabase secrets set --env-file <that file>`.

## Releasing (Windows)

Centsy for Windows ships as an MSIX package through the Microsoft Store,
which signs it (ADR-067). `tool/build_msix.ps1` builds the app with the
same release flags as Android (obfuscation, symbols in
`build/symbols/windows`) and packages it into `build/msix/centsy.msix`.

- **Test package, on this computer:** once, in PowerShell as
  administrator, `tool/msix_test_certificate.ps1` makes a self-signed
  certificate (`%USERPROFILE%keyscentsy-msix-test.pfx`, outside the repo)
  and trusts it on this computer; it has the Store publisher, so the test
  install is the same app the Store updates later. Then
  `powershell -ExecutionPolicy Bypass -File tool/build_msix.ps1 -Test`
  and install it with `Add-AppxPackage -Path build\msix\centsy.msix`
  (double-clicking it opens App Installer where that works).
- **Store upload:** `msix_config` in pubspec.yaml holds Partner Center's
  Product identity (`FRNZ.Centsy`). Run `tool/build_msix.ps1 -Store`
  with the production `-DartDefine` values listed in the script, and
  upload `build/msix/centsy.msix` in Partner Center.
