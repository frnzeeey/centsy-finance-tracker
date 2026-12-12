# Google Play: Data safety, permissions and policy answers

*Draft answers for the product owner (M7.7), from the code as of 2026-12-12. Google's form changes; check each answer against the form's own help text when filling it in. "Collected" means sent off the device to us or our providers; data that stays on the device is not declared.*

## 1. Overview questions

| Question | Answer | Why |
|---|---|---|
| Does your app collect or share any of the required user data types? | **Yes** | Email (accounts), purchase history, and financial records when sync is on |
| Is all of the user data collected by your app encrypted in transit? | **Yes** | Release builds reach only `https` backends (ADR-043); Android allows cleartext only in debug builds |
| Do you provide a way for users to request that their data is deleted? | **Yes** | In the app (Settings → Account → Delete account, M5.7) and the web page in `ACCOUNT_DELETION_PAGE.md` |
| Account creation | **Users can create an account with email (one-time code)**; the app works without one | |

## 2. Data types

Every type below is **optional** (only with an account, or with sync turned on) and **not shared** (our processors, Supabase and Gmail, act on our behalf, which Google does not count as sharing).

| Category → type | Collected | Optional? | Purposes | Notes |
|---|---|---|---|---|
| Personal info → **Email address** | Yes | Optional (account) | Account management; App functionality | Sign-in codes are emailed through Gmail |
| Financial info → **Purchase history** | Yes | Optional (buying Pro) | App functionality; Account management | Product, state, dates and a SHA-256 of the purchase token (ADR-057) |
| Financial info → **Other financial info** | Yes | Optional (sync, Pro) | App functionality | Synced records, readable on the server (not end to end) |
| Files and docs | **Check:** see §3 | Optional (cloud backup, Pro) | App functionality | Cloud backups hold attachments, encrypted on the device |
| App activity, App info and performance, Device or other IDs, Location, Contacts, Photos, Messages, Audio, Health, Web browsing | **No** (by Centsy) | | | No analytics or crash reporting (SECURITY_REQUIREMENTS §2) |

**Device or other IDs:** sync sends a random device id (a UUID made by the app, not a hardware or advertising id) to tell a user's devices apart. Google's definition covers identifiers tied to a device; a random per-install id used only for sync is usually not declared, but declare it under "Device or other IDs → App functionality, optional" if in doubt.

**IP address:** our server's sign-in records keep the IP address of each sign-in. Google treats IP address as "Approximate location" only when it is used to derive location; we do not. Confirm against the form's help text.

## 3. Open points to decide before submitting

1. **End-to-end encrypted cloud backups.** Google lets developers leave out data that is end-to-end encrypted so that no one but the user can read it. Cloud backups qualify (passphrase-encrypted on the device, ADR-051). Recommendation: leave out "Files and docs" and "Other financial info" *for cloud backup*; financial info is declared anyway because of sync.
2. **Google Play Billing's own logging (N5, SECURITY_REQUIREMENTS §2).** The Play Billing Library sends Google usage logs while connected. Google's guidance for its own libraries: declare what the SDK collects in your app. Check the Play Billing Library's current "Data safety" note from Google; if it lists data, declare it (probably "App info and performance → Diagnostics" collected by Google, for app functionality).
3. **Sign-in record retention** (Supabase's `auth.audit_log_entries` and platform logs): confirm what the hosted project keeps and for how long, then fill the privacy policy's bracketed retention.

## 4. Permissions (from `android/app/src/main/AndroidManifest.xml` and plugins)

| Permission | Why | Play declaration |
|---|---|---|
| `INTERNET` | Sign-in, sync, cloud backup, plan checks (only with an account) | None |
| `POST_NOTIFICATIONS` | Bill and card payment reminders (asked when the first reminder is set) | None |
| `RECEIVE_BOOT_COMPLETED` | Re-schedule reminders after a restart | None |
| `USE_BIOMETRIC` | Optional app lock | None |
| `com.android.vending.BILLING` | Buying Pro | None |

No exact-alarm, location, camera, contacts, storage or SMS permission. (Phase 8 receipt scanning may add camera later: update this page then.)

## 5. Other Play Console answers

| Item | Suggested answer |
|---|---|
| App category | **Finance** |
| Financial features declaration | **Personal finance: budgeting / expense tracking.** Not a bank, loan, payment, investment, crypto or insurance app; it moves no money |
| Ads | **No ads** |
| Target audience | 18+ (a finance app; keeps away from Families policy). [Product owner to confirm; match PRIVACY_POLICY §10] |
| Content rating (IARC) | No violence, sexual content, gambling, drugs or user-to-user communication; no location sharing; digital purchases **yes** → expected rating Everyone / 3+ |
| News app | No |
| Government app | No |
| Health | No |
| Data deletion URL | The published `ACCOUNT_DELETION_PAGE.md` |
| Privacy policy URL | The published `PRIVACY_POLICY.md` |
| App access (for review) | Everything works without signing in. To review Pro features, give a test account or license testers: [product owner] |
