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
