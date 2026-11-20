# Centsy — Initial Project Audit

**Date:** 2026-11-21
**Scope:** Entire repository at `centsy_finance_tracker/`
**Auditor role:** Phase 0 discovery

## 1. Summary

The repository is an **unmodified `flutter create` scaffold**. There is no product code, no architecture, no database, no authentication, and no backend integration. Nothing has to be migrated or preserved apart from the platform runner folders.

So there is **no rewrite risk**. The main risks are the defaults the scaffold ships with (package IDs, debug release signing, unused platforms), and these must be fixed before the first release.

## 2. Toolchain

| Item | Value |
|---|---|
| Flutter | 3.44.8 (stable, revision `058e0af2c2`, 2026-07-23) |
| Dart | 3.12.2 |
| DevTools | 2.57.0 |
| Dart SDK constraint (`pubspec.yaml`) | `^3.12.2` |
| Version control | **None.** The folder is not a git repository |

## 3. Inventory

| Area | Current state | Assessment |
|---|---|---|
| `lib/` | `main.dart` only (122 lines, counter demo) | Replace with the app shell in Phase 1 |
| `test/` | `widget_test.dart` (counter smoke test) | Replace |
| Dependencies | `cupertino_icons` only | None of the target stack is installed |
| Dev dependencies | `flutter_test`, `flutter_lints ^6.0.0` | Keep. Add stricter lints |
| `analysis_options.yaml` | Default `flutter_lints`, no custom rules | Strengthen (strict casts/inference/raw types) |
| State management | None | Riverpod to be adopted |
| Navigation | None | go_router to be adopted |
| Database | None | Drift + SQLite to be adopted |
| Auth / backend | None | Supabase (candidate), Phase 5 |
| Docs | Default README | Replaced by `docs/` |
| Platforms present | android, ios, linux, macos, web, windows | Only **android + windows** are in scope |

## 4. Platform configuration findings

### Android (`android/app/build.gradle.kts`, `AndroidManifest.xml`)
- `namespace` and `applicationId` are `com.example.centsy_finance_tracker`. **Must change before any Play Store upload** because the application ID is permanent once published.
- Release build is **signed with debug keys** (`signingConfig = signingConfigs.getByName("debug")`). This is a release blocker.
- `android:label="centsy_finance_tracker"`. Must become "Centsy".
- min/target SDK inherit Flutter defaults. Set them explicitly once plugin requirements are known (notifications, billing, secure storage).
- No `INTERNET` permission in the main manifest. That is correct for guest mode. Add it in Phase 5.
- `android/local.properties` contains machine-specific SDK paths and must not be committed (it is already in the default `.gitignore`).
- Backup: there are no `android:allowBackup`/`dataExtractionRules` settings. For a finance app, decide explicitly whether Android Auto Backup may copy the SQLite database (see SECURITY_REQUIREMENTS.md).

### Windows (`windows/`)
- `BINARY_NAME`, window title, and `Runner.rc` metadata are all `centsy_finance_tracker` / `com.example`. Must be rebranded.
- Default 1280×720 window with no minimum size. A minimum size is needed for the desktop layout.
- Default Flutter `app_icon.ico`.
- No MSIX packaging config yet. Distribution channel undecided (see risk R-08).

### Unused platforms (ios, linux, macos, web)
- Out of scope. **Web is unsafe for this design:** Dart `int` is 53-bit on web, which breaks the int64 minor-unit guarantee, and Drift on web needs a different storage backend.
- Recommendation: remove `ios/`, `linux/`, `macos/`, `web/`. This is a deletion, so it needs **user approval** (rule 20). Until then they stay but are unsupported.

## 5. Weaknesses and risks found

| # | Finding | Severity | Action |
|---|---|---|---|
| A-1 | No version control | High | `git init` before Phase 1 (needs user go-ahead) |
| A-2 | `com.example` application ID | High (permanent once published) | Choose the final reverse-DNS ID in Phase 1 |
| A-3 | Release signed with debug key | High (release blocker) | Keystore + signing config in Phase 7 |
| A-4 | Default lints only | Low | Strict analyzer settings in Phase 1 |
| A-5 | Unused platforms add build noise and imply support | Low | Remove after approval |
| A-6 | Naming inconsistency in the master prompt ("Saldora", "Censty", "Centsy") | Medium (branding/legal) | **Centsy** adopted per the locked decision. Trademark search pending |

## 6. Reusable components

None. All product code will be new.

## 7. Migration risk

None. No user data, schema, or published package exists yet. This is the cheapest point to get the ledger model, IDs, and package identifiers right.
