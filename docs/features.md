# Keihi features added on feat/more-features

Each feature is an extension: scanning, OCR, Gemini parsing, validation, save, edit, delete, Undo, totals and the
dashboard work as before. Every new Firestore field is optional (missing means the old behaviour), and everything
new is under `users/{uid}/...`, covered by the existing owner-only rule in `firestore.rules`. AI calls go through
`GeminiService.askJson`, which runs the same model chain (`GeminiService.chain`) as scanning, so quota cooldowns are
shared; only compact text is sent (no photos, no email, no uid).

The Ledger shows at most the **Ask Keihi** bar and **one smart card**, in this order: a budget alert, a monthly bill
suggestion, the monthly insight (`smart_card_slot.dart`).

## Phase 1

### 1. Category budgets
- **Entry:** Settings > Budget and currency opens **Budgets** (`screens/profile/budgets_page.dart`): the overall
  monthly budget and one soft RM field per category, each with this month's progress bar. A Currency card says
  everything is in RM.
- **Fields (profile `users/{uid}`):** `categoryBudgets` (map, category -> RM; replaced as a whole on save, so a
  cleared budget is removed) and `budgetAlertsDismissed` (map, `"yyyy-MM"` -> {category: highest threshold closed}).
  `monthlyBudget` and the Ledger ring are unchanged.
- **Alerts:** a smart card when a category reaches 80% and again at 100% (once each per month; "Got it" closes it).
  After a receipt is saved, the same alerts come as a local notification, once per account, month, category and
  threshold on this phone (`services/budget_notify.dart`, remembered in the device-only `DeviceStore`). Saving
  never waits for this.
- **Code:** `models/budgets.dart` (pure rules), `Repo.saveBudgets`, `Repo.dismissBudgetAlert`.

### 2. Tax relief year summary
- **Entry:** the summary icon (tooltip "Year summary") on the Tax relief screen, or Settings > Data and privacy >
  Export tax relief PDF, opens **Year summary** (`screens/ledger/year_summary_page.dart`), with a chip per year that
  has receipts.
- **Shows:** every relief of that year's rules (tagged or not) with the total claimed from tagged items, the cap,
  what is left and a bar; tags whose key is no longer in the rules are still listed; the total tagged and the total
  counted up to each cap; the note "This is a guide ... not tax advice".
- **Export PDF:** `services/relief_summary.dart` builds an A4 PDF (the `pdf` package; there was no PDF export
  before) with the table and, per relief, the receipts behind it (date, merchant, item, amount), then opens the
  Android share sheet. Read-only: it never changes tags.
- **Fields:** none.

### 3. Ask Keihi
- **Entry:** the **Ask Keihi** bar at the top of the Ledger, and Settings > AI and scanning > Ask Keihi.
- **How:** `services/ask_keihi.dart` computes, in Dart, monthly totals per category (13 months), yearly totals, top
  merchants, tax relief tagged this year and last, the biggest receipts and the last 90 days as rows
  (`date | merchant | category | RM | tax tag`), capped at 12,000 characters (oldest rows dropped first). Gemini gets
  only that plus the question, and is told to answer only from it, briefly, with RM figures, and to say "I can't tell
  from your receipts." otherwise. No notes, ids, email, photos or OCR text are sent.
- **Chat:** mascot, three suggested questions, a text field above the keyboard, Clear. Kept in memory only.
  Offline, busy (rate limit) and other errors show the worried mascot and a Retry.
- **Privacy:** one new point in the privacy notice and the Privacy screen ("Ask Keihi and insights").
- **Fields:** none.

### 4. Monthly insights
- **Entry:** the smart card on the Ledger (when there is no budget alert, the month has 3 or more receipts, and it
  was not closed this month), and an **Insights** section on Transactions when a month is chosen.
- **How:** `services/insights.dart` computes the top category, change against last month, the biggest receipt,
  unusually large receipts (3 times the month's median and RM 50 or more) and the days above the daily average. The AI
  writes 3 short sentences and one suggestion from those facts only. Without the AI, the facts are shown as they are.
- **Cache:** `users/{uid}/insights/{yyyy-MM}` = `{sentences, suggestion, statsKey, generatedAt}`. Reused while the
  numbers are the same; when they change, rewritten at most once a day. One load per session and set of numbers.
- **Fields:** profile `insightDismissed` (the month key of a closed card).

### 5. Warranty and return reminders
- **Entry:** "Warranty or return until" on the review and edit screen: chips 7 days, 30 days, 1 year, 2 years
  (from the receipt date), Custom and Clear.
- **Field (transaction):** `warrantyUntil` (Timestamp). Written only when set; removed on edit when cleared.
- **List:** a "Warranty" tag on the row while it is active ("Warranty: 12 days" in the accent colour from 30 days
  before the end), and a **Warranty** filter chip on Transactions.
- **Reminder:** a local notification at 9:00, 7 days before the end (`services/reminders.dart`,
  `flutter_local_notifications` 22.3.3 with `timezone`; scheduled as an exact instant in UTC, inexact alarm mode,
  so no exact-alarm permission). Cancelled when the date is cleared or the receipt deleted; back after Undo. After
  sign-in only the signed-in account's reminders are kept; logging out clears them all. Android 13+ asks for
  permission the first time a warranty or a category budget is set.
- **Android setup:** `POST_NOTIFICATIONS` and `RECEIVE_BOOT_COMPLETED` permissions and the plugin's two receivers in
  `AndroidManifest.xml`; core library desugaring in `app/build.gradle.kts`. (Version 23 of the plugin needs compile
  SDK 37 and a newer Android Gradle plugin, so 22.3.3 is pinned.)

## Phase 2

### 6. Share to Keihi
- **Entry:** Keihi in the Android share sheet for one or more images (`ACTION_SEND` and `ACTION_SEND_MULTIPLE`,
  `image/*`): a gallery photo, an e-wallet screenshot...
- **How:** a small MethodChannel (`keihi/share`) in `MainActivity.kt`, no package: Android decodes the image (JPEG,
  PNG, WebP, HEIF, turned the right way up) and saves it as a JPEG of at most 2048 px at quality 85, the same
  limits as the gallery picker, in the app's cache folder. `services/share_intake.dart` keeps it in
  `pendingShare` until the Scan screen takes it (`ScanPageState.scanShared`), and from there it goes through
  exactly the "Choose from gallery" path: the privacy notice, OCR, the photo check, Gemini, the review screen.
- **Cases:** cold start (the share opens Keihi), already open (`singleTask`, so the open app gets the share), not
  logged in (the images wait while the login screen shows, then are read), several images ("Scan N images?",
  then one at a time, each reviewed and saved before the next; "Image 2 of 3" on the busy screen), a file that
  isn't an image (a friendly message; skipped in a batch with a note), and a receipt being read or reviewed (never
  interrupted: the shared images are read after it).
- **Field (transaction):** `source` = `'shared'` for these receipts. Older values (`'scan'`, `'manual'`, none) read as
  before; any unknown value still reads as `'scan'`.
- **Android setup:** two intent filters and `launchMode="singleTask"` in `AndroidManifest.xml`.

### 7. App lock
- **Entry:** Settings > Data and privacy > **App lock** ("Require fingerprint or face to open Keihi. On this phone
  only."), off by default. Turning it on needs a fingerprint or face set up on the phone and one successful check;
  without one, a sheet explains how to add one and the switch stays off.
- **How:** `services/app_lock.dart` (the `local_auth` package): fingerprint or face, with the phone's PIN, pattern
  or password as the fallback. Locked at a cold start, and after 30 s or more in the background. The lock screen
  (`widgets/lock_screen.dart`, the hiding mascot) covers the app from `MaterialApp.builder`; the app keeps running
  underneath, so nothing is lost and a scan is never interrupted. Back does nothing while locked.
- **Never locks for Keihi's own trips out:** the document scanner, the camera and gallery pickers, the PDF picker,
  the share sheet, opening a saved PDF and the PIN screen itself run inside `AppLock.outside(...)`, so going to the
  background for them never locks (tested in `test/app_lock_test.dart`). If the phone no longer has any PIN,
  fingerprint or face, the lock turns itself off rather than shutting the user out.
- **Stored:** on the phone only (`DeviceStore`, key `appLock`), never in Firestore.
- **Android setup:** `MainActivity` extends `FlutterFragmentActivity` (needed by the fingerprint prompt) and
  `USE_BIOMETRIC` is in `AndroidManifest.xml`.

## Phase 3

### 8. Monthly bill suggestions
- **Rule** (`services/recurring.dart`, pure Dart): receipts grouped by `Repo.storeKey` (so "UNIFI." and "Unifi" are
  one store); a bill is monthly when last month and the months right before it (3 or more in a row) each have a
  receipt within 10% of last month's amount and within 5 days of its day. Not suggested when this month already
  has a receipt within 10% of the usual amount. The card shows from 5 days before the usual day.
- **Card:** "Looks like a monthly bill: Unifi, about RM 131.67" with **Add for this month** (Add expense filled in
  with the store, amount, category, payment and this month's day, source `'recurring'`; nothing is saved until the
  user saves it), **Remind me monthly** (a local notification at 9:00 on that day each month, on the 28th for the
  29th to 31st; then "Reminder on"), **Not recurring** (with Undo), and the close button (hidden for this month).
- **Fields:** `users/{uid}/recurringDismissed/{storeKey}` = `{notRecurring: true, at}` or `{snoozedMonth: "yyyy-MM"}`;
  transaction `source` = `'recurring'` (counts as typed in, like Add expense). No background jobs: everything is
  worked out when the Ledger is shown.
- **Reminders** are kept per account on the phone (`DeviceStore` key `monthlyReminders:<uid>`), put back after
  sign-in and cleared on logout, like warranty reminders.
- Delete account now also removes `insights` and `recurringDismissed`.

### 9. Receipts in other currencies
- **Fields (transaction, all optional):** `currency` (ISO code; missing = `"MYR"`), `originalAmount` (in that
  currency), `fxRate` (RM for 1 unit), `fxRateDate` (`"yyyy-MM-dd"`, the day the rate applies to) and
  `fxRateSource` (`BNM`, `Blended` or `Typed`; missing for a typed rate's date and for receipts saved earlier). `amount` stays the RM figure, so every total, budget, chart and insight is
  unchanged; these fields are written only for another currency and removed on edit when it is changed back to RM.
- **AI:** the receipt schema has an optional `currency` (ISO 4217); the prompt asks for the amounts as printed,
  never converted. Anything unusable, "RM" or a missing code reads as MYR (`models/currency.dart`, `currencyOf`).
- **Rates (`services/fx_service.dart`):** `FxService.getRate(code, date)` asks the free Frankfurter API (no key,
  `dart:io` HttpClient) for `/v2/rate/<code>/MYR?date=...&providers=BNM`; Bank Negara Malaysia first, the blended rate
  when BNM has none for that currency or only one over 7 days old. Weekends and holidays give the nearest earlier
  published day. Never called for MYR. Cached on the phone (`DeviceStore` `fx:<code>:<yyyy-MM-dd>`): a past day
  forever, today for 12 hours; 6 s timeout; on any error the cached rate for that day, else the newest cached rate
  for that currency (`fx:<code>:latest`), else null. Only the currency code and the date are sent.
- **Review screen:** for a foreign receipt, a Currency card under the Total: the amount on the receipt, an
  editable rate ("1 USD in RM"), a chip with where it came from ("BNM, 7 Dec 2026", "Market rate, ...", "Rate you
  entered"), "Original: USD 12.00, rate 4.42, RM 53.04" and a note that card and e-wallet charges add the bank's
  margin. The rate is fetched in the background (a shimmering chip; saving waits only for a rate, never for the
  screen). The three numbers are linked (`screens/scan/foreign_amounts.dart`): editing the original or the rate
  updates the Total; typing the Total works out rate = RM / original. A typed rate is never replaced by a fetched
  one; a new date fetches again unless the rate was set by hand. Offline with nothing cached: "No rate available.
  Enter one" with Try again, and the last typed rate for that currency (`DeviceStore` `fxRate:<code>`, saved only
  for typed rates) is filled in. A saved receipt keeps its RM amount and exact rate until they are edited. An RM
  receipt has a "Paid in another currency?" button instead; "Change" picks the currency, MYR goes back to ringgit.
  The number checks compare the receipt's own currency.
- **Detail and export:** the paper receipt shows "Paid USD 12.00 at 4.42 (BNM, 7 Dec 2026)"; the tax relief PDF's
  Paid in cell has the currency, original amount, rate and the rate's source and date. Keihi has no CSV export.
- **Lists:** the row shows the original amount in a smaller line under the RM amount.
- **Tax relief:** item prices stay in the receipt's currency, so relief sums use `Txn.rmOf(item)` (converted at the
  saved rate): the relief page, year summary, PDF and Ask Keihi count RM.
- **Export:** the year summary PDF's receipt table has a "Paid in" column ("USD 12.00 at 4.45", or "RM").

### 10. Currency converter (`screens/converter/converter_page.dart`, `models/converter.dart`)
- **Entry:** the Ledger's first quick tile, **Currency** (it replaced Budget). The budget is opened from the home
  header instead: the budget ring and the "Budget RM ..." line open Budgets (the rest of the card still opens the
  transactions); Settings > Budget and currency is unchanged; with no budget the header's "Set a monthly budget"
  button stays.
- **Screen:** From (typed, up to 2 decimals) and To (read-only, follows after 300 ms), each with a round code badge,
  code and name; a swap button (a short overshooting turn, instant with reduce animations); the rate line ("1 USD = RM
  4.42") with its source and date, "Last updated ..." for a cached rate, "Offline. Using the rate from <date>" when
  the internet could not be reached, and Refresh. No rate at all: the worried mascot and "Connect to the internet to
  get a rate" with Try again; typing never waits. The result is read aloud as "100 US dollars is 442 ringgit".
- **Rates:** `FxService.lookup` for each side (RM is never fetched), so any pair is the cross rate through RM, with
  the older date and "BNM" only when both sides are BNM. The picker has search, Recent (last 5), Popular and every
  currency Keihi supports (`kCurrencies`, MYR included).
- **Add as expense:** opens the existing Add expense sheet (`ReviewPage.manual(prefill:)`) with the foreign side
  (From, or To when From is RM): its amount, the RM amount and the exact rate with its source and date, in the
  existing currency fields. Nothing is saved until the user saves. Copy result and Reset are tonal.
- **Stored:** nothing in Firestore. On the phone only: `converter:pair` (the last pair, first time USD to MYR) and
  `converter:recent`.

## Duplicates, privacy and Teach Keihi (fix/duplicates-privacy-learned)

### Duplicate controls
- Ledger: the "All transactions" tile (the same as "See all") became **Export**, and later (fix/quick-tiles)
  **Ask Keihi** (the same page as the bar; Export PDF moved to Settings); the four tiles open four different places (`quick_actions.dart`, tested). The Tax relief card at the
  bottom is display only (its Details button opened the same page as the Tax relief tile). The avatar is a plain
  picture (Profile is a tab); the mascot is decoration. Today has a sun and Last 7 days a date range, so only the
  month picker has a calendar. The Ask Keihi bar has no search icon.
- Profile: no back arrow (a root tab; the phone's back button returns to the Ledger from Scan and Profile), more
  room above the avatar, and "Manage" instead of "See all" and "+N more" for learned stores.

### Privacy in plain words
Six short sections, the same icons: When you scan, Stays on your phone, Saved online, We don't keep, When you ask
Keihi, Your choice (`widgets/privacy_notice.dart`, `screens/profile/privacy_page.dart`). Each fact of the old text is
kept (tested); the sentences that left something out say it too (the OCR text and the learned stores go with a scan,
imported PDFs, Google's servers, the names of tax relief items in Ask Keihi).

### Teach Keihi (learned stores)
- **Stored as before:** `users/{uid}/stores/{Repo.storeKey(name as read)}` with `from`, `to`, `category`, `payment`,
  `totalLabel`, `items`, `scans`, `updatedAt`. New optional fields: `aliases` (other spellings: renamed or merged
  ones and new spellings of a known store) and `notSame` (keys of stores the user said are different). Old entries
  read as before. Still owner-only under the existing rule.
- **Grouping** (`memory/store_groups.dart`, read time only, nothing rewritten): `normStoreKey` lowercases, removes
  accents and punctuation, single spaces, and drops company words and tags (SDN BHD, BHD, BERHAD, (H), (M), a company
  number in brackets, trailing commas). Entries sharing a normalised name or alias are one store; its main entry is
  the one with a category, then the most scans.
- **Matching** (scans and saves, priority unchanged: learned memory, then tax relief rules, then Gemini): the stored
  key, the corrected name, an alias, then the normalised name. Saving a receipt whose store is already known under
  another spelling now writes into that entry (adding the spelling as an alias) instead of creating a duplicate.
- **Profile:** one chip per store, with the display name (`storeLabel`), the category icon and the category ("· No
  category" when none). A tap opens the **store sheet**: the category chips, "Next time Keihi sees this store, it will
  file it under ...", "Used in N receipts, last seen ...", "Also update N past receipts" (off by default; on, a confirm
  with the count and a note that totals by category change, then only those receipts' `category` field), Rename
  (the old spelling stays an alias), Merge into... (likely duplicates first, confirmed) and Forget this store (only
  the learned entries, with Undo).
- **Manage** (Settings > Data and privacy > Learned stores; Profile's "What Keihi has learned" section was removed as a duplicate, fix/profile-remove-learned): search, a "Needs attention" filter (duplicates, Others, no
  category), a banner "N possible duplicates" (several entries of one store, or names within a small edit distance)
  with Merge and "Not the same", swipe to forget with Undo, and Forget all. Nothing is merged or forgotten without
  the user.
- **Tax relief per store:** the memory keeps a relief choice per item, not per store, so there is no "Automatic /
  Always / Never" setting to show.

## Device-only storage
`services/device_store.dart` keeps a small JSON file in the app's private folder for state that belongs to the
phone, not the account: which budget alerts were already notified, whether the app lock is on, the monthly bill
reminders, the last typed exchange rate per currency, the fetched exchange rates and the converter's last pair
and recent currencies.

## User testing (feat/user-testing)

- **Entry:** Settings > Help improve Keihi: Share feedback ("Takes 20 seconds", first, highlighted) and Take the short
  test ("About 5 minutes"). Expert review only when `kEvaluatorMode` is true; Results (researcher) only for
  `kResearcherUid`. `kUserTestingEnabled = false` in `lib/config/feature_flags.dart` hides all of it and sends nothing.
- **Share feedback:** one screen: "How is Keihi so far?" and five faces; a face shows an optional comment, Send and
  "Anonymous. No receipts or personal details are sent."; a thank-you with a check mark closes itself after 2 s.
  Stored as quick feedback with category "other".
- **Short test:** one intro (5 small tasks, about 5 minutes, anonymous, stop any time) and Start, which records the
  agreement with its date and makes a random tester code (T and 7 letters or digits) that is never shown. Five task
  cards (big Start, a pulsing dot, "I'm done", then How did it go, Did you get stuck, five faces, and Skip or Add a
  comment; time measured silently), then the 8 PSM1 statements, the 10 SUS statements (words, one per screen), the
  optional PSSUQ part (`kIncludePssuq`) and three open questions (Skip or Add a comment).
- **End:** "Thank you!" with an optional "Help us read the results (optional)" card (who you are, age group, alone or
  watched; Skip), Done and Next person. The response is sent from here, so it carries those answers; Next person
  clears the agreement, code and unsent task answers, and the next tester starts at the intro.
- **Scan prompt:** after a tester's 3rd saved scan, one "How was scanning?" sheet (at most once in 14 days, never after
  they have sent anything).
- **Expert review (evaluators):** Nielsen's 10 heuristics with guiding questions; per heuristic No issue found or issues
  with screen, severity 0 to 4 and a recommendation.
- **Results:** SUS against 70, PSSUQ subscales, satisfaction against 4.0, completion (strict and with help), time,
  stuck level and ease per task, heuristic issues by severity; filters by group and About you; Chapter 4 tables to
  copy; Share as CSV.
- **Stored:** `userTesting/{id}` (type, participantCode, createdAt, appVersion, deviceModel, group, the optional
  About you fields and the answers with their scores); never the uid, email or receipt data. Offline, Firestore
  sends it later. At most 20 a day per phone. Rules: `docs/user-testing-rules.md` (not deployed).
