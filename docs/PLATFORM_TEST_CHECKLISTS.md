# Centsy — Platform test checklists (M7.5)

For the person running the device passes before release. Each checklist names the device, what to do and what you should see. Tick a box only when you have seen the result yourself. Write down anything that differs, with the device, its Android or Windows version and a screenshot, under **Findings** at the end. Then hand it back to be fixed.

What was already run on the development PC and its emulator is in §8. You do not need to repeat those runs, but the checks marked **by hand** need a person and a real device. No test replaces them.

Supported platforms: **Android 7.0 (API 24) to Android 16 (API 36, the target)**, phones and tablets, and **Windows 10 and 11** (x64). The app makes no network calls unless the build is given a backend (README).

## 0. Devices and builds

| # | Device | Why |
|---|---|---|
| A1 | A mid-range Android phone (e.g. 4–6 GB RAM, a 2–3 year old mid-tier chip), Android 13 or later | PRD §7 budgets: cold start under 2 s, smooth scrolling at 50,000 transactions |
| A2 | An old Android phone or emulator, **Android 7 or 8** (API 24–27) | The lowest supported version: the app lock's fallback theme, no notification permission prompt |
| A3 | A small phone, **360 dp wide** (or display size set to largest) | Layout at 200 % text |
| A4 | An Android tablet, or a phone in landscape | The wide layout (sidebar) on Android |
| W1 | A Windows 11 PC, 100 % and 150 % or 200 % display scaling | Keyboard, Narrator, file dialogs, Windows Hello |
| W2 | A Windows 10 PC (if available) | The oldest supported Windows |

Builds:

- **Behaviour checks:** a release build of the store candidate, installed fresh. Android: `flutter build apk --release`, signed with the upload key when `android/key.properties` is present (README; M7.6). A phone that has a debug-signed Centsy can't take it as an update: uninstall first, which deletes its data. Since M7.6 the app ID is `com.frnz.centsy`: an older `app.centsy` install stays as a separate app beside it (move data by backup and restore). Windows: the test MSIX package from `tool/build_msix.ps1 -Test` (README "Releasing (Windows)"), or `flutter build windows --release` for the bare app.
- **Integration tests** (§7) run from a computer with the device plugged in, with USB debugging on.
- Before you start, write down the build's commit (`git log -1 --oneline`) at the top of your findings.

## 1. First run and everyday use (every device)

- [ ] Fresh install, first launch: onboarding appears, no sign-in is asked for, and no network permission prompt or connection happens (Android: airplane mode on still works throughout).
- [ ] Record a first expense from the dashboard within 60 s of first launch.
- [x] On a short phone (A2 or A3), with the keyboard up after typing the amount: the category grid starts under the floating Save bar. Scrolling brings it up. Note whether that feels awkward (a product decision, not a bug). *M7.5, Android 7.0 emulator (411 × 683 dp), the recurring form: with the keyboard up after the amount, "Category" is the last line above the floating save bar and the grid sits under it; scrolling brings it up. Not awkward enough to call a bug; left for the product owner to judge.*
- [x] Add an account, an income, a transfer between two accounts and a split expense. The dashboard, the account page and Activity agree on every balance. *Phone, M7.5 (over adb): a Cash account at 1,000, income 2,000, a transfer 500 and a split expense 300 (Food 200, Transportation 100): Home, Accounts, the Gcash page (running balance 5,000 → 4,950 → 6,950 → 6,450 → 6,150) and Activity agree; the transfer is not counted as spending. Found and fixed: register rows read "bal." aloud; they now say "balance after" ("owed after" on cards and loans).*
- [x] Edit an expense's amount; delete one and use **Undo** on the toast. *Phone, M7.5: 50.00 edited to 75.00 (the day's total followed); deleted, the toast's Undo brought it back.*
- [x] Close the app completely (swipe it away / close the window) and open it again: everything is still there. *Phone, M7.5: closed (force-stopped) and reopened many times in the pass; everything stayed.*
- [x] Rotate the phone (A1, A4) while the Add form is half filled: what you typed is kept. *Phone (A1), M7.5: amount, category and payee kept through landscape and back.*
- [x] Android: leave the app on the Add form, open several heavy apps (or *Developer options → Don't keep activities*), come back. The app reopens without losing saved data. (Unsaved form text may be lost; note whether it is.) *Phone, M7.5, Don't keep activities on: the half-filled form came back with its amount, category and payee.*
- [x] Android back gesture / back button: closes sheets and forms first, then leaves the section, then leaves the app from the dashboard. Never loses a saved transaction. *Phone, M7.5: the More sheet closes, then Activity goes back to Home, then the app closes. Note for a product decision: Back on a filled form closes it without asking (the typed transfer was dropped; nothing saved was lost).*
- [x] Android: dark theme from the system, and Settings → Appearance → Theme Light / Dark. Status and navigation bars stay readable in both. *Phone, M7.5: Device follows the system (dark and light); Light on a dark system and Dark on a light system both keep the status bar icons readable and the gesture bar visible.*

## 2. Navigation dock (Android phones) and sidebar (Windows, tablets)

- [x] Phone (A1, A3): the floating dock shows Home, Activity, the raised **Add** button in the middle, Reports and More. The Add button sits centred on the dock's top edge, above the system gesture bar. *A1 (TECNO), M7.5: as described, in light and dark.*
- [x] Tap each item: the right section opens and its icon turns the brand colour. Add opens the new transaction form full screen; closing it brings the dock back. *A1, M7.5: each section opens with its icon in the brand colour; Add opens full screen and closing it brings the dock back.*
- [x] Scroll the dashboard and Activity: the dock stays put and nothing important hides under it at the bottom of the list. *A1, M7.5: at the bottom of Home the last card clears the dock.*
- [x] Gesture navigation and 3-button navigation (Settings → System → Navigation): the dock clears both. *A1, M7.5: the dock moves up over the 3-button bar; content scrolls behind the translucent system bar, buttons readable. Back on gestures after.*
- [ ] Tablet or landscape (A4), and Windows: the sidebar replaces the dock; at a short window (Windows, about 900 × 530) the sidebar scrolls and Settings is reachable. *A4 passes, M7.5, Medium Tablet emulator (Android 15, 1280 × 800 dp): landscape shows the sidebar with all eight sections and no dock; portrait (800 dp) the labelled rail; at 200 % text the sidebar fits and "Savings Goals" shrinks rather than breaking. At density 480 (853 × 533 dp, the Windows short window) with 200 % text the rail scrolls and Settings opens. **Found and fixed:** scrolled, the rail slid under the status bar, its icons over the clock (the rail's own status bar padding was inside the scroll view); the safe area is now outside it. Windows remains.*
- [ ] Windows: resize the window from wide to narrow and back. The layout switches between sidebar and dock without losing the open screen.

## 3. Account deck on the dashboard (phones)

- [x] With 3 or more accounts, drag the deck up and down with a finger: one card moves at a time; a short drag springs back; a hard fling moves one card only. *A1, M7.5 (adb, 3 accounts): a drag moves one card; a 40 px drag springs back; a hard fling from card 1 lands on card 2.*
- [x] A drag *beside* the deck scrolls the page; a drag *on* the deck does not. *A1, M7.5: dragging on the deck leaves the page still; dragging the Recent list below scrolls it.*
- [x] The Previous / Next buttons and "2 of N" agree with the front card. Tapping the front card opens that account. *A1, M7.5: Next / Previous match "n of 3"; tapping the front card opened Cash.*
- [ ] Drag frame times on A1: §7 (`card_deck_test`, profile). Note anything that stutters to the eye.

## 4. Screen readers

### 4a. TalkBack (Android, A1 and A3)

Turn TalkBack on (Settings → Accessibility → TalkBack). Use swipe right / left to move, double-tap to activate.

- [x] Onboarding and the first expense can be completed with TalkBack alone. *Done on the phone after clearing its data (M7.5, TalkBack 17.2): no step needed sight.*
- [x] Every button and field is announced with a name (no "unlabelled", no "button" alone). List any that are not. *Phone's accessibility tree (M7.5): no pressable item without a name on Home, Activity, Reports, More, Accounts, Budgets, Goals, Recurring, Settings, New transaction and a transaction's sheet; fields are named by their labels. Found and fixed: the amount field's "₱" was a stop of its own; the field now says "Amount, Philippine Peso". Heard: nothing unnamed in the TalkBack passes (onboarding, first expense, Home, Activity, Reports, Settings, the PIN pad, a transaction's sheet).*
- [x] Amounts are read as money, e.g. "minus 18,776.00 Philippine Peso", not as digits and symbols. *M7.5: figures are spoken as money in the phone's tree; sentences with the symbol ("Average spending ₱61.82 a day so far", Reports' insights) were heard with TalkBack and read properly; the amount field says "Amount, Philippine Peso" (heard).*
- [x] **The dock's reading order:** Home, Activity, New transaction (the raised Add button), Reports, More (with another section open: "More, Budgets open"). Checked in the phone's accessibility tree and heard with TalkBack 17.2 on the TECNO phone (M7.5). The raised Add button is reached in that order, not first or last.
- [x] **Dropdown fields:** double-tap the Currency field in New account and "Paid from" in New transaction. Does the list open? (They offer an expand action rather than a click.) Heard on the TECNO phone (M7.5): both lists open on a double-tap and an option is picked with another. With the keyboard up, "Paid from" sits at the bottom edge of the form; close the keyboard (or scroll with two fingers) to reach it.
- [x] **The account deck:** announced as "Accounts", with the front card as its value ("GCash, 2 of 5"). Swipe up / down (or the TalkBack adjust gesture) moves to the next / previous card and announces it. Double-tap opens it. Heard on the TECNO phone (M7.5).
- [x] Charts in Reports and on the dashboard: each has a spoken summary; the decorative brand mark is skipped. *Heard on the phone (M7.5): Reports' "Last 6 months", one line per month with both figures; Home's "This month" (money in, spent, each category with its share and amount). Swiping right past the last visible item scrolls the page on to Accounts.*
- [x] Toasts (e.g. after deleting) are announced, and their Undo can be reached before they go. *M7.5 finding, fixed: "Transaction deleted" was announced, but went (4 s) before TalkBack reached Undo, so two deletes meant to be undone stayed. A toast with an action now stays while a screen reader is on, until used, dismissed (TalkBack's actions menu) or replaced. Heard again on the new build: Undo is still there when reached, and the row comes back.*
- [ ] Dialogs (delete, restore, sign-in code): focus moves into them and back out when closed. *M7.5: deleting a transaction has no dialog (the sheet's Delete, then Undo on the toast); the sheet took focus. The restore and sign-in code dialogs still to hear.*
- [x] The app lock screen: the PIN keys are announced, and the PIN digits are not read aloud as you type. *Heard with TalkBack on the phone (M7.5) on the PIN setup screen, which uses the same `PinEntry` as the lock screen.*

### 4b. Narrator (Windows, W1)

Turn Narrator on (Ctrl + Win + Enter). Use Tab / Shift+Tab and Narrator's scan mode (Caps Lock + Space).

- [ ] Every sidebar item, button and field is announced with its name and role.
- [ ] Tab order follows the screen top to bottom, left to right; focus is always visible; nothing traps focus.
- [ ] Activity: Shift+Tab from the bottom of the list walks up the rows to the search field.
- [ ] The account deck (390 px wide window, where the deck shows): focused, the arrow keys move cards and Narrator reads the new front card; Enter opens it.
- [ ] Amounts are read as money.
- [ ] Dialogs take focus and return it when closed; Escape closes them.

## 5. Text size, contrast and keyboard

- [ ] A3 at the largest font size (200 %) and largest display size: no text is cut off or overlaps on the dashboard, Add, Activity, an account page, Budgets, Goals, Recurring, Reports and Settings. The category grid keeps every label whole. *M7.5, on A1 at 200 % text and the largest display size (about 302 dp): "Net / wor / th", "Expen / se" in the quick actions and "Activ…" / "Repo…" in the dock. Fixed with whole-word layout (DESIGN_SYSTEM §31): figures move under their labels, one-line labels shrink; the accessibility sweep now fails on any split word at 300 and 360 px. Then on a 360 dp emulator at 200 % (non-linear): category names still broke or were cut ("Shoppin / g", "Housi…"), Activity's names read "Sal…", Settings rows split words; fixed (drawn-size shrinking, first-word minimum, `WholeWordsText`), and every listed screen then reads whole on the emulator. Still to look at on A3 itself and on the phone with the new build.*
- [ ] Windows at 200 % text (Settings → Accessibility → Text size) and at 150 % / 200 % display scaling: the same screens.
- [x] Settings → Appearance → **Reduce transparency**: glass surfaces become solid and stay readable. *Phone, M7.5: the dock and the More sheet turn solid and stay readable.*
- [x] Android: Settings → Accessibility → **Remove animations**: the app's motion is reduced and nothing waits on an animation. *Phone, M7.5: the deck's Next shows the next card with no frame in between; the Add form opens and closes at once; saving an expense and its toast wait on nothing.*
- [ ] Windows keyboard only (no mouse): record an expense, edit it, delete it, restore a backup. **Ctrl+N** opens the new transaction form; **Ctrl+1 … Ctrl+8** open the sidebar's sections in order; Save is reached with Tab and pressed with Enter or Space.
- [ ] Windows high contrast theme (Settings → Accessibility → Contrast themes): text stays readable (note what does not adapt).

## 6. Platform features

### 6a. App lock (Settings → Privacy)

- [ ] Turn on **App lock** with a PIN, then **Unlock with fingerprint / face** (A1) or **Windows Hello** (W1). Close and reopen: the lock shows, and the biometric prompt is the system's own.
- [ ] A2 (Android 7–8): the biometric prompt appears and the lock screen looks right (the fallback theme). *M7.5, Android 7.0 emulator: the lock screen looks right (light fallback theme, keys, "Forgot PIN?") and the PIN unlocks. With a fingerprint enrolled (and the screen lock it needs), local_auth reports none (`canCheckBiometrics` false, no biometrics listed), so Settings offers no fingerprint switch: the prompt could not be tried. Needs a real Android 7–8 phone with a fingerprint reader to tell an emulator quirk from a missing feature.*
- [x] Wrong PIN several times: the waiting time shows; the right PIN then works. *Phone, M7.5: the third wrong PIN warns "2 tries left before a short wait", the fourth "1 try left"; after the fifth a 28-second countdown shows and the keys are disabled; the right PIN works after it.*
- [ ] **Forgot PIN:** the device's own screen lock unlocks the app.
- [x] **Lock when away:** set it to 1 minute, leave the app (home button / minimise) for over a minute, come back: it is locked. Under a minute: it is not. *Phone, M7.5: away 30 s, Home came back unlocked; away 70 s, "Centsy is locked".*
- [x] Open a file picker (Restore, Attach a receipt) and come back after more than the lock time: the app does **not** lock you out of what you were doing in an unexpected way (note what happens). *Phone, M7.5, Lock when away 1 minute: 80 s in Restore's open screen, then Back: still unlocked, on Your data (its own pickers get up to 10 minutes).*
- [x] **Hide in recent apps** (Android): the recent-apps preview is blank and screenshots of Centsy are blocked. Turned off, both work again. *Phone, M7.5: on, the window is SECURE, a screenshot is black and the Recents card is blank grey; off, the card shows Settings and the flag is gone.*

### 6b. Backup and restore (Settings → Your data → Back up, restore and export)

- [ ] Back up with a passphrase. Android: the system's save dialog opens; save to Downloads and to Google Drive (if signed in). Windows: the Save dialog opens; save to Documents. Note how long "Preparing" takes on A1 (the passphrase work).
- [ ] Export CSV; open the file in a spreadsheet app: amounts and dates are right. *Phone, M7.5: All transactions saved through the system save screen as `centsy-transactions-20261211.csv` in Downloads (1.1 KB, UTF-8 with BOM); read as text, every row's date, account, signed amount and category is right, the transfer is two rows and the split two rows with one ID, and the accounts add up to Home's ₱10,600. Still to open in a spreadsheet app.*
- [ ] Restore that backup on the same device: a wrong passphrase is refused with a clear message; the right one restores and the app reopens with the same balances.
- [ ] Uninstall and reinstall (Android) or, with the app closed, move the app's data folder aside (Windows: `%APPDATA%\Centsy\…`, the application support folder; for the MSIX package on a computer that never ran Centsy unpackaged, `%LOCALAPPDATA%\Packages\FRNZ.Centsy_s5essqw5evpye\LocalCache\Roaming\Centsy\…`, which uninstalling the package deletes), then go through onboarding and restore the backup from Settings → Your data: every balance comes back, and the onboarding's empty profile is replaced. (Onboarding itself offers no restore; note whether you looked for one there.)
- [ ] Restore a backup made on Windows on Android, and the other way round.
- [x] Try to restore a file that is not a backup (a photo, a PDF): refused with a clear message; nothing changed. *Phone, M7.5 (an XML file): "This isn't a Centsy backup. Choose a file ending in .centsy that Centsy made with Back up. Nothing …"; the data is unchanged.*

### 6c. Reminders (Recurring, and card payment reminders)

- [x] Android 13+ (A1): setting the first reminder on a recurring item asks for notification permission. Refusing still saves the item, and the toast explains. *M7.5, phone (Android 16, data cleared): saving the first recurring item with a reminder asked "Allow Centsy to send you notifications?"; allowed, the item saved and the 9:00 alarm was booked. Refused on the Android 17 emulator (release build, fresh install): "Don't allow", the item is saved and listed as due, and the toast says "Internet added. Reminders won't show until you allow notifications for Centsy in system settings" with Undo.*
- [x] A2 (Android 7–8): no permission prompt; reminders arrive. *M7.5, Android 7.0 emulator (release build), the clock moved to just before 9:00: saving a recurring item with a reminder asked nothing; the reminder ("Internet, ₱1,500.00 due tomorrow") arrived at 9:00 with Centsy in the background, and tapping it opened the item. **Found and fixed:** its small icon was a grey square (the full-colour launcher icon, which Android draws as a silhouette); reminders now use a white Centsy mark, `drawable/ic_notification`, generated with the other brand assets and kept from resource shrinking.*
- [x] Set a recurring item due tomorrow with a reminder. It arrives at about 9:00 (Android delivers it inexactly, within minutes). *2026-12-12, the product owner's phone (the one with the Transsion power manager): the Wi-Fi bill's due-date reminder arrived at 9:00 as expected.*
- [ ] Tap the reminder: Centsy opens on that item. A card payment reminder opens the card.
- [ ] Restart the phone before 9:00: the reminder still arrives.
- [ ] Windows: the same reminder appears as a toast; clicking it opens Centsy on the item.

### 6d. Attachments

- [ ] Attach a photo taken with the camera app, a HEIC photo (if the phone saves HEIC) and a PDF to an expense. Each opens from the transaction.
- [ ] Windows: attach a JPEG and a PDF through the Open dialog.

### 6e. Accounts, sync and Pro (builds with a backend only)

These need the hosted project (M7.6) and a Play licence tester. They are listed in IMPLEMENTATION_STATUS (M6.3 "Before release", item 6).

- [ ] Sign in with an emailed code on A1 and W1; sync both ways; edit the same transaction on both while offline and resolve the conflict.
- [ ] Cloud backup and restore on another device.
- [ ] Buy each product, cancel, grace and hold, refund, restore on a second device, switch monthly ↔ yearly (licence tester).
- [ ] Signed out or as a guest, Android makes no connection to Google Play (no `datatransport` job in `adb logcat`).

## 7. Integration tests on a real device

Run from the project folder with the device connected (`flutter devices` gives its id). Keep the JSON files the profile runs write in `build/` and attach them.

| Test | Command | Expect |
|---|---|---|
| Shell | `flutter test integration_test/app_shell_test.dart -d <id>` | Passes |
| First transaction | `flutter test integration_test/first_transaction_test.dart -d <id>` | Passes; prints the time (budget 60 s) |
| Encrypted database | `flutter test integration_test/database_test.dart -d <id> --no-uninstall --dart-define=DB_TEST_RESET=true --dart-define=DB_TEST_EXPECT_RUN=1`, then again with `--dart-define=DB_TEST_EXPECT_RUN=2` and no reset | Both pass (data survives the restart) |
| Backup and restore | `flutter test integration_test/backup_restore_test.dart -d <id>` | Passes; prints the passphrase work time |
| Reminders | `flutter test integration_test/reminders_test.dart -d <id>` | Passes |
| Account deck | `flutter test integration_test/card_deck_test.dart -d <id>` | Passes |
| Start-up, 50k and 200k | `flutter drive --profile --driver=test_driver/perf_driver.dart --target=integration_test/startup_perf_test.dart -d <id> --dart-define=CENTSY_PERF_N=50000` (then `200000`) | Dashboard on screen well under 2 s at 50k |
| Scrolling 50k | `flutter drive --profile --driver=test_driver/perf_driver.dart --target=integration_test/transactions_scroll_test.dart -d <id>` | Few frames over 16 ms |
| Glass scrolling | `… --target=integration_test/scroll_perf_test.dart -d <id>` | Few frames over 16 ms |
| Deck drag | `… --target=integration_test/card_deck_test.dart -d <id>` | Few frames over 16 ms |
| Process cold start | `flutter run --profile --trace-startup -d <id>`, then read `build/start_up_info.json` | `timeToFirstFrameMicros` under 2,000,000 on A1 |

## 8. Already run on the development PC

Run on 2026-12-11 (M7.5) with debug builds unless marked profile, on emulators and on a physical phone (below). Emulators run on a fast PC with an emulated GPU. Their frame times say nothing about a phone, but they show that each test works on that Android version.

| Test | Windows 11 (1264 × 761) | Android 17 emulator, Pixel 10 Pro (API 37, 427 × 952) | Android 15 emulator, Medium Tablet (API 35, 1280 × 800) | Android 7.0 emulator (API 24, the lowest supported, 411 × 683) |
|---|---|---|---|---|
| Shell | Passes (sidebar) | Passes (dock; Add button centred on the dock's top edge) | Passes (sidebar) | Passes (dock) |
| First transaction | Passes, 3.8 s | Passes, 5.3 s | Passes, 5.5 s | Passes, 5.4 s (after the test fix below) |
| Encrypted database, two runs | Both pass; 50k seeded in 8.4 s, balance sheet 10 ms, full check 680 ms | Both pass (SQLite3 Multiple Ciphers 2.5.0); balance sheet 11 ms, full check 679 ms | — | Both pass; balance sheet 10 ms, full check 570 ms |
| Backup and restore (lost key) | Passes; backup from the screen 1.1 s | Passes; backup 1.6 s, restore check 0.5 s, backup from the screen 1.2 s | Passes; backup 1.5 s, restore check 0.6 s | Passes; backup 1.4 s, restore check 0.6 s |
| Reminders (the real plugin) | Passes | Passes (the system holds the replanned reminders, not duplicates) | Passes | Passes (no permission prompt below Android 13) |
| Account deck | Passes (390 × 844 view) | Passes | — | Passes |
| Start-up at 50k (profile) | M7.3: dashboard 169 ms | Dashboard 406 ms after the database starts to open; register 225 ms; reconciliation 638 ms | — | — |
| Scrolling 50k (profile) | Not repeated (M3.2, M7.3) | Passes; first rows 324 ms, filter 120 ms; build 1.6 ms a frame on average; 343 of 1,971 frames over 16 ms, all raster (the emulator's GPU) | — | — |
| Process cold start (profile, `--trace-startup`) | — | First frame built at 0.31 s, drawn at 2.6 s (the emulator's GPU compiling shaders on the first draw) | — | — |

Earlier device runs (IMPLEMENTATION_STATUS): the dock, deck and glass frame times on the Pixel emulator (N1, N5, F2, D10) and the Android accessibility tree (R7, labels and amounts in words).

**On a physical phone:** TECNO Camon 40 Pro 5G (TECNO CM7), Android 16 (API 36, the target), MediaTek Dimensity 7300 (MT6878), 8 GB RAM, 393 × 886 dp, a 120 Hz screen. A mid-range phone, device A1 above.

| Test | Result |
|---|---|
| Shell, first transaction, encrypted database (two runs, ARM build), backup and restore, reminders, account deck (debug) | All pass. First transaction 10.9 s in a debug build (budget 60 s); passphrase backup 4.2 s and restore check 1.1 s in debug |
| Process cold start (profile, `--trace-startup`, 3 runs) | First frame on screen at **1.22 s** on the first launch after install, then **0.40 s** and **0.35 s** (PRD: under 2 s) |
| Start-up at 50k (profile) | Dashboard **327 ms** after the database starts to open; register 309 ms; reconciliation 802 ms; 5 of the frames over 16 ms |
| Start-up at 200k (profile) | Dashboard 1.56 s; register 623 ms; reconciliation 2.5 s |
| Scrolling 50k (profile) | First rows 313 ms, filter 146 ms; build 2.8 ms and raster 6.2 ms a frame on average; **47 of 2,055 frames** over 16 ms (2 %) |
| Glass scrolling (profile) | Dashboard 3 of 1,091 frames over 16 ms with glass, 4 of 1,094 opaque; Activity 30 of 1,226 with glass, 32 of 1,224 opaque. The blur costs nothing measurable |
| Account deck drag (profile) | **Found and fixed:** 233 of 1,197 frames (19 %) over 16 ms, build 4.4 ms average (p90 9.4 ms). The deck rebuilt every card on every frame of a drag (280 card builds for one card's drag in the widget test). After the fix, two runs: 109 and 129 of about 1,240 (9–10 %), build 3.0 ms (p90 5.4–5.6 ms, worst 14 ms); what remains is raster (8.3 ms average), the cards themselves |

The tests count a frame as slow when its build and raster times *together* pass 16.7 ms, which overstates dropped frames (the two run on separate threads), and this phone runs at up to 120 Hz, where the budget is 8.3 ms.

**Found on Android 7, in the test:** on the 683 dp screen with the keyboard up, the category grid sat under the floating Save bar, and the first-transaction test tapped "Food" through the bar. The test now scrolls the tile into view before tapping, as a person would. (Since the phone pass below, a form with the keyboard up stops above its Save bar, so nothing sits under it any more.) One run of the database test hung for 25 minutes in `adb install` on this emulator; run again, it passed.

**Hands-on on the same phone** (release build, signed with the debug key; driven over adb, with the person for the fingerprint and the unlock after a restart):

| Item | Result |
|---|---|
| TalkBack | TalkBack was turned on, but adb cannot make its gestures (taps and keys go to the app, not to TalkBack), so the **phone's accessibility tree** was checked instead. **Found and fixed:** the account-type and category tiles, the PIN keys, the dashboard's Expense, Income and Transfer, and a split line's category were announced as buttons with no click action, so a double-tap did nothing (onboarding, the first expense and unlocking were impossible with TalkBack). The backdrop of every sheet was called "Scrim"; it is now "Close". A day in Activity with one transaction was one node with its header ("Thu, Nov 19, spent that day …, Meralco …"); each row is now its own. The recurring form's date buttons read "Change starts" and "Set an end ends"; now "Change start date", "Set an end date". Dock order Home, Activity, New transaction, Reports, More; "More, Accounts open"; the deck is a SeekBar named "GCash, 1 of 3, Accounts", which TalkBack adjusts with a swipe up or down; the PIN says "0 digits entered", never the digits. Still to be heard by a person |
| Fingerprint unlock | Passes: turning it on and opening the locked app show the phone's own prompt ("Confirm to unlock Centsy this way", "Unlock Centsy"); the fingerprint opens the app; cancelled, the PIN screen shows and the PIN opens it where it was |
| Hide in recent apps | Passes: on, the window is `FLAG_SECURE`, screenshots are black and the recent-apps card is blank; off, all three come back |
| Back up through the save screen | Passes: the system's save screen opens in Downloads with `centsy-backup-<date>.centsy` filled in, about 4–8 s after Back up (the passphrase work); the file is saved (361 KB). With Lock when away set to Immediately, coming back from the save and open screens does not lock the app. The passphrase sheet hides itself from screenshots (Android 15+ does this for password fields) |
| Restore through the open screen | The open screen lists the backup; a wrong passphrase says "That passphrase doesn't open this backup."; the right one shows what the backup holds and restores. **Found and fixed:** from Settings the app then stayed on "Opening Centsy" (the data was restored, as a restart showed). Closing the database waited for screens' query streams that Riverpod had paused; it now closes without waiting. The device test restores from Settings too now: 0.8 s on this phone |
| Typing in forms | **Found and fixed:** with the keyboard up, the field being typed in ("Amount you owe now") sat behind the floating Add account bar. The four forms with a floating bar now stop above it while the keyboard is up |
| Attach a camera photo | Passes: a photo taken with the camera app (JPEG; this phone does not save HEIC) attaches through the system picker (about 8 s to open) and opens from the transaction |
| Reminders | The first reminder asks for notification permission (Android 13+). The reminder is scheduled with the system for Dec 12 at 9:00 (and Jan 12). **After a restart:** Android delivered the start-up broadcast to Centsy's receiver 29 minutes after boot (the phone works through it one app at a time), and the receiver ran. Five seconds later the phone's own power manager (Transsion "Usf_Hiber") froze Centsy and logged "proxy alarm" for it. From then on Centsy's two reminders are counted as pending but are missing from the system's alarm list, both after the restart and simply whenever Centsy sits in the background. Opening Centsy brings them back into the list; leaving it takes them out again. **Still open, and the real test:** does tomorrow's 9:00 reminder arrive with Centsy in the background? If not, on this phone it needs Centsy allowed to run in the background (Phone Master or battery settings, auto-start), and the app may need to say so |

The dashboard once looked washed out (the whole app lighter, until the app was restarted) after an install over the old one; it did not happen again in a second try. Watch for it.

**Not run here, needs a person or hardware:** Android 8–14 (7.0, 15 and 17 ran on emulators, 16 on the phone), a second physical phone, TalkBack's restore dialog (the rest of TalkBack was heard on the phone and passes), Narrator by ear, Windows Hello, Windows 10, a delivered reminder, Play Billing.

## Findings

| # | Device and version | Checklist item | What happened | Screenshot |
|---|---|---|---|---|
| | | | | |
