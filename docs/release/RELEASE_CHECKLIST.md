# Release checklist (1.0)

*M7.7. What is left between the code and the two stores, who does it, and the facts the privacy texts rest on. Tick items here as they are done; IMPLEMENTATION_STATUS keeps the history.*

## 1. Before submitting

### Product owner decisions
- [ ] Public contact email for both stores and the privacy policy (a dedicated address is better than a personal one).
- [ ] Publisher name to show in the policy (as on Play and the Microsoft Store), and a postal address if a store asks for one.
- [ ] Where to publish `PRIVACY_POLICY.md` and `ACCOUNT_DELETION_PAGE.md` at stable public URLs. Without a domain: Google Sites, a public GitHub Pages repository holding only these pages, or a Notion public page. Whatever is chosen must stay up as long as the app is listed.
- [ ] Minimum age (recommended 18+) and content-rating answers (`PLAY_DATA_SAFETY.md` §5).
- [ ] Final prices (D-3) and the Play products (monthly, yearly, lifetime).
- [ ] The open points in `PLAY_DATA_SAFETY.md` §3 (end-to-end encrypted backups, Play Billing's own logging, sign-in record retention).

### Accounts and builds
- [ ] Play developer account verified; Play Console app created for `com.frnz.centsy` (M7.6).
- [ ] Play billing settings, the Pub/Sub push subscription with authentication, and the billing Edge Functions deployed (M7.6).
- [ ] Switch on the free limits and the server's cloud gate together, once the Play products exist (D-10).
- [ ] Release builds with the production backend, the production entitlement key and `CENTSY_ENFORCE_LIMITS=true` (README; F5).
- [ ] The remaining device passes in `PLATFORM_TEST_CHECKLISTS.md` (M7.5).

### Store pages
- [ ] Listings from `STORE_LISTINGS.md`, screenshots made with sample data only.
- [ ] Data safety form from `PLAY_DATA_SAFETY.md`; privacy policy and deletion URLs entered.
- [ ] Microsoft Store: listing, age rating, privacy URL, the `-Store` MSIX upload (ADR-067).

## 2. Facts the privacy texts rest on

Re-check these whenever the code changes; if one stops being true, change the policy, the in-app notice (`lib/features/auth/presentation/privacy_notice.dart`) and the Data safety form together.

| Statement | Where it is true |
|---|---|
| No account or internet needed; no network calls without a backend | CLAUDE.md, `backend_config.dart`; only `auth`, `sync`, `cloud_backup`, `entitlements` data classes use `http` |
| Local database encrypted; Android auto-backup off | ADR-014, SECURITY_REQUIREMENTS §2 |
| No analytics, no crash reporting; release logs without error text | ADR-063, SECURITY_REQUIREMENTS §2 |
| Server keeps the email; codes sent through Gmail SMTP | ACCOUNT_AND_AUTHENTICATION, ADR-067 |
| Sync: records but not attachments; readable on the server; deletes remove payloads | ADR-044, SECURITY_REQUIREMENTS §5 |
| Cloud backup: encrypted on the device with the user's passphrase; 3 kept, 100 MiB | ADR-051, ADR-069 |
| Purchases: product, state, dates and the token's SHA-256; Play Billing's own logging | ADR-057, SECURITY_REQUIREMENTS §2 (N5) |
| Deleting the account deletes the account, synced data, backups and purchase records at once | ADR-052; `on delete cascade` on `centsy_sync` and `centsy_billing.entitlements` |
| Server in Singapore (Supabase) | ADR-067 |
| Permissions: internet, notifications, boot, biometric, billing | `android/app/src/main/AndroidManifest.xml`, the `in_app_purchase` plugin |

## 3. After release
- [ ] Watch Storage use in the Supabase dashboard against the 800 MiB stop (ADR-069), and egress against 5 GB a month (gap analysis Q-3).
- [ ] Keep the hosted project active (free projects pause after a week without use, Q-2).
- [ ] Gmail sends about 500 codes a day at most: move to a transactional sender if sign-ins approach that (ADR-067).
