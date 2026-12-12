---
title: Centsy Privacy Policy
permalink: /privacy/
---

# Centsy Privacy Policy


**Effective:** December 12, 2026
**Who we are:** Centsy is made by FRANZE ("we"). Contact: centsy.official@gmail.com.

## The short version

- Centsy works fully **without an account and without the internet**. Everything you enter stays on your device, encrypted.
- We have **no ads, no analytics and no tracking**. We never sell your data or share it for marketing.
- Receipts you scan are read **on your device**. On Android, Google's ML Kit (which does the reading) sends Google device and app diagnostics, never the receipt (section 1).
- An account is **optional**. With one, we keep your email address. Your financial records leave your device only if you turn on **sync** or **cloud backup**, and cloud backups are encrypted with a passphrase only you know.
- You can **delete your account** in the app at any time, and everything we hold for it is deleted at once.

## 1. Using Centsy without an account

Your accounts, transactions, budgets, goals, attached files (such as receipt photos) and settings are stored only on your device, in a database encrypted with a key kept in your device's secure storage. Centsy sends none of it anywhere, and Android's automatic backup to Google Drive is turned off for Centsy.

Backups you make to a file go where you choose to save them. You can protect them with a passphrase; a backup saved without one can be read by anyone who has the file.

Receipts you scan are read on your device: on Windows by Windows' own text recognition, on Android by Google's ML Kit, which runs on the phone. The photo and its text are never sent anywhere. When you scan a receipt on Android, ML Kit sends Google information about the device and the app (such as the phone model, Android version and Centsy's version) for its diagnostics, as described in [Google's ML Kit data disclosure](https://developers.google.com/ml-kit/android-data-disclosure); not the receipt.

Reminders are scheduled on your device. An app lock (PIN or biometrics) is optional and checked on your device; we never receive your PIN or biometric data.

## 2. If you create an account

You sign in with your email address and a one-time code. We keep:

- **Your email address**, to send you sign-in codes and recognise your account.
- **A record of each signed-in device**: when it signed in and last refreshed its sign-in, and the IP address and app details (user agent) it connected from. It keeps you signed in and helps keep accounts secure. It is deleted when you sign out on that device, when you delete your account, or automatically once the device has not used Centsy's server for 90 days.
- **Server request logs** kept by our server provider, which include IP addresses, for a short time (see section 7).
- **Your plan**: whether you have Centsy Pro, from which store, and until when (see section 5).

Signing in uploads none of your financial records.

## 3. If you turn on sync (Centsy Pro)

Sync is off until you turn it on. Then your records (such as accounts, transactions, budgets, goals, debts, recurring items, categories and settings, but **not** attached files) are copied to your account on our server so your other devices can have them. They are encrypted in transit and in storage, but **not end to end**: our server can read them, because it checks that every transaction balances before accepting it.

When you delete a record, its contents are removed from the server at once. Turning sync off stops copying; deleting your account deletes everything synced.

## 4. If you turn on cloud backup (Centsy Pro)

Cloud backup is off until you turn it on. Then a backup of all your data, attached files included, is uploaded to your account about once a day. **It is encrypted on your device with a passphrase only you know before it leaves**, so neither we nor our providers can read it. If you lose the passphrase, we cannot recover the backup.

Our server can see only a backup's date, its size and the Centsy version that made it; nothing about what is inside, not even how many records it holds.

Your account keeps your 3 latest cloud backups, up to 100 MB in total; older ones are deleted automatically. Turning cloud backup off keeps the backups in your account until you delete them or your account.

## 5. Buying Centsy Pro

On Android, purchases are made through **Google Play**; we never see your payment details. So that a purchase belongs to your account, Centsy gives Google Play a one-way fingerprint of your account id (not your email). To give you Pro, we check the purchase with Google and keep: the product, its state (active, cancelled, expired, refunded), its dates, and a one-way fingerprint of the purchase (not the purchase token itself).

While you buy or restore a purchase, Google Play's billing software sends Google its own usage data, as it does for every app sold through Google Play. That is covered by [Google's Privacy Policy](https://policies.google.com/privacy).

## 6. Who processes your data for us

| Provider | What for | What they handle |
|---|---|---|
| Supabase, Inc. (servers in Singapore) | Our server: accounts, sync, cloud backups, plan checks | Your email, sign-in records, synced records, encrypted backups, plan |
| Google (Gmail) | Sending your sign-in codes | Your email address and the code |
| Google Play | Purchases on Android | Your purchase, under Google's own terms |


They process data only to provide these services to us. We do not sell, rent or share your data with anyone else, and we do not use it for advertising or profiling.

Your data may be stored and processed outside your country (Supabase's servers are in Singapore). We rely on our providers' safeguards for such transfers.

## 7. How long we keep it

- **On your device:** until you delete it or uninstall Centsy (uninstalling deletes it; keep a backup file if you want it back).
- **On our server:** your email, plan and synced data for as long as you have an account; cloud backups as described in section 4. Deleting your account deletes them at once.
- **Signed-in device records:** until you sign out on that device or delete your account, and never more than 90 days after the device last used our server.
- **Server request logs:** kept by Supabase for about a day on our plan, then deleted automatically.
- Your purchase records are deleted with your account. Google Play keeps its own record of your purchase under Google's terms.

## 8. Deleting your account and your rights

You can delete your account in **Settings → Account → Delete account**. Your synced data, cloud backups and account are deleted from our server immediately; the data on your device stays. You can also ask us to delete it by email: see https://frnzeeey.github.io/centsy-finance-tracker/delete-account/.

Under the Philippine Data Privacy Act of 2012 (RA 10173), and similar laws where you live, you can ask to access, correct, delete or receive a copy of your personal data, and object to its processing. Most of this you can do in the app (Settings → Your data exports everything as a file). For anything else, email centsy.official@gmail.com; we answer within 30 days. You may also complain to the National Privacy Commission (privacy.gov.ph).

## 9. Security

The database on your device is encrypted. Connections to our server use HTTPS. Each account can reach only its own data on the server. No method is perfectly secure, so please keep your device, your passphrases and your email account protected.

## 10. Children

Centsy is meant for adults (18 and over). We do not knowingly create accounts for anyone younger.

## 11. Changes

If we change this policy, we will update the date above and, for important changes, tell you in the app before they apply.

## 12. Contact

FRANZE · centsy.official@gmail.com
