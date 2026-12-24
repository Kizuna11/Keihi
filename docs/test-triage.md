# Integration test triage

The second phone run is at the end of this file.

## First phone run

Run: `scripts/run_tests.ps1`, profile mode, device f0fac095, 24 Dec 2026, 22:12. 17 PASS, 11 FAIL, 2 MANUAL; timings P2, P3 and P5 timed out.

**Verdict: every failure was a test problem. No app bug was found**, so no app code changed. All the fixes are in `integration_test/` and `test_driver/`. None of the fixed cases has been re-run on the phone yet: run `.\scripts\run_tests.ps1 -Cases F01,F02,F03,F07,F10,F14,F18,F19,F21,F22,F23,P2,P3,P4,P5` to check them.

## The common cause: typing went nowhere

`IntegrationTestWidgetsFlutterBinding` sets `registerTestTextInput => false` (flutter `integration_test.dart:99`), so the test keyboard is not installed. `WidgetTester.enterText` then sends the text to client `-1`, which no field listens to. In debug mode an assert would catch this; **in profile mode the text is dropped without an error.**

A second effect came with it. Tapping a field opened the phone's real keyboard, which shrank the screen and scrolled the form. Finders skip widgets outside the visible part of a list, so fields scrolled out of view could no longer be found.

**Fix:** `useTestKeyboard(t)` (`harness.dart`) registers the test keyboard at the start of every case, before the app's fields connect. It has to be per case because the binding resets it between tests. `typeInto` now also checks that the field holds the typed text, so this can't fail silently again.

## One entry per case

| Case | Verdict | Evidence | Fix |
|---|---|---|---|
| F01 Register and log in | Test | The email and password never reached the fields (see above). `_submit` then shows "Enter your email." / "Enter your password." (`login_screen.dart:94`), neither of which the test waited for | Test keyboard |
| F02 Wrong password | Test | Same: with empty fields the "Wrong email or password" error can't appear | Test keyboard |
| F03 Reset password | Test | Same: the reset sheet takes the email from the empty field, says "Enter your email." (`auth_errors.dart:56`) and never sends the link, so "Check your email" never shows | Test keyboard |
| F07 Edit fields and save | Test | "Bad state: No element" came from `scrollTo`. On the review screen the note is in *Store and date*, above *Category* (`review_page.dart:510-516`). After scrolling down to the category chips, the old `scrollTo` kept scrolling down, never built the note field, and `ensureVisible` got an empty finder | `scrollTo` searches down to the end, then back up, and stops at each end. `typeInto` scrolls to the field by itself |
| F10 Save in airplane mode | Test | "Total" *is* the amount field's `InputDecoration.labelText` (`review_page.dart:597`), on Add expense as on a scan; it is not separate text. But typing the store name opened the real keyboard, the form scrolled, and the Total field, the first thing on the page, was outside the visible area, where finders skip it | Test keyboard (no real keyboard, no scroll). Fields are found by their decoration label (`fieldLabelled`) and scrolled to when needed |
| F14 Set a monthly budget | Test | "500" never reached the field, so Save budgets saved 0 and the check `monthlyBudget == 500` rightly failed. The closing `Navigator.pop` had a second bug, the same as P3 | Test keyboard; `appContext` fix (P3) |
| F18 Ask Keihi | Test | The question was never typed, so `_send` returned on an empty question (`ask_keihi_page.dart:73`) and the question bubble the test waits for never appeared | Test keyboard |
| F19 Warranty reminder | Test | Same as F10 (the Total field) | As F10 |
| F21 App lock | Test | The lock screen asks for the fingerprint by itself as soon as it shows (`lock_screen.dart:43`). The fake prompt said yes at once, so the app unlocked within a frame, before the test looked for the Unlock button. The app behaved correctly | The fake prompt now cancels the first, automatic prompt. The test checks that the app stays locked with "Keihi stays locked. Tap Unlock to try again.", then that Unlock asks again and opens the app. This is stricter than before: it checks the automatic prompt, the cancel path and the button |
| F22 Receipt in another currency | Test | Same as F10 (the Total field) | As F10 |
| F23 Currency converter | Test | "100" never reached the amount field, so there was nothing to convert and Copy result stayed disabled ("Expected: not null") | Test keyboard |
| P2 save a receipt | Test | Same as F10 (the Total field) | As F10 |
| P3 open the ledger | Test | Run 1 worked (0.87 s); run 2's set-up failed with "No element". `appContext` looked up `HomeShell` with a finder that skips offstage widgets, and HomeShell is offstage while the transactions page covers it | `appContext` uses `skipOffstage: false` |
| P5 Ask Keihi answer | Test | Same as F18 | Test keyboard |

## Also fixed while triaging

- **A failed sign-in looked green.** A check run with a wrong account showed that if the test account can't sign in, `setUpAll` stops before any case runs. The run then reports "all tests passed" with no rows. Now every case that needs the account is recorded as FAIL with the reason (`not run: the test account could not sign in (...)`), and `run.json` says so too. That check run, on 24 Dec at 22:39, ran nothing and created nothing: Firebase refused to create an account with a one-letter password. It did overwrite `run.json`, which has been put back to the 22:12 run.
- **Failure notes say where.** A FAIL now ends with the test file and line (`at app_test.dart:146`). "Bad state: No element" alone didn't say which step failed, and `run.json`'s failure details only said "Instance of 'FlutterErrorDetails'".
- **The summary counts only this run.** The driver records which rows the run wrote (`functionalThisRun` in `run.json`), and the runner's summary counts only those.

## App start: what it measures

The old "app start (cold)" (0.28 to 0.30 s) was **not a cold start**. It ran inside the test process, with the Flutter engine and Firebase already started, and timed only building the app widget up to the Ledger with its month total. That's much faster than opening the app from the launcher.

- It is now called **app start (warm, in-process)**, with that explanation in the notes column. The next run's driver drops the old mislabelled "app start (cold)" row from `performance.csv`, so the 0.28 s number can't be mistaken for a cold start.
- A true cold start is measured by `.\scripts\run_tests.ps1 -ColdStart`. It installs a profile build of the real app, force-stops it, starts it 3 times with `adb shell am start -W`, and records Android's **TotalTime**: from process start to the first frame. That frame is Keihi's start-up intro, which hands over to the Ledger within 1.5 s; the row's notes say so. Afterwards the profile build is left on the phone, so install your release APK again.

## Timings: one meaning per cell

- Each `run1`/`run2`/`run3` cell is **one clean run in seconds**. A failed try writes no number, only a note ("try 2 failed: ... at app_test.dart:...").
- A run only counts once the app is back where the next run starts (`after` succeeded).
- After a failed try the app is started again, and the action is tried up to 5 times to get 3 clean runs.
- `average` is written only when there are 3 clean runs. With fewer, the timing test fails, so it can't pass on partial data.

## Decisions (ambiguous, simplest option taken)

- `-Cases` skips `flutter analyze` and `flutter test`; those are for the full run. The summary shows them as SKIP.
- With `-Cases`, the CSV files keep the other cases' rows from earlier runs, and the re-run cases' rows are replaced. A full run starts from empty files.
- The cold start is measured to Android's first frame (`TotalTime`), the standard Android number, rather than to the Ledger. Measuring to the Ledger would need a marker in the app, and the task said not to change app behaviour.
- F21 still fakes the fingerprint prompt (a system dialog). What it checks is Keihi's lock logic and screen, not the phone's sensor.

## Second phone run

Run: as reported, 27 of 28 automated cases PASS; the CSV of that run has F01, F02, F03 and F07 as FAIL. Timings: P2 "save a receipt" averaged 9.64 s; "app start (cold)" recorded 0 of 3 runs.

**Verdict: F01 to F03 were a real app bug, fixed in the app with a regression test. F07, P2 and the cold start were test problems.** None of the fixes has been run on the phone yet: run `.\scripts\run_tests.ps1 -Cases F01,F02,F03,F07,P2 -ColdStart` to check them.

| Case | Verdict | Evidence | Fix |
|---|---|---|---|
| F01, F02, F03 (Email holds "" after typing) | **App bug** | The test keyboard was installed and the tap reached the field, yet the text went nowhere. Cause: `Stagger` (`lib/widgets/motion.dart`) returned the fade-and-slide wrapper while its entrance animation ran, and the bare child once it had ended. The login screen's fields sit in `Stagger`s; the first `setState` after the animation (the focus listener `_refresh` when Email is tapped) changed the widget tree's shape, so Flutter built a new `TextField`. The focused `EditableText` and its keyboard connection were thrown away on that first tap. A real user would see the keyboard close or not type on the first tap after the login screen settles | `Stagger` keeps the same widgets before and after the animation (at the end they show the child as it is). Regression test: `test/login_first_tap_test.dart`. It fails without the fix ("same instance as EditableTextState ... defunct") and passes with it |
| F07 (ITEST MART not found) | Test | The receipt was saved with Entertainment and the note (the `waitForTxn` check above line 160 passed). After a save from a scan, the review page pops back to the **Scan** tab; the Ledger is offstage in the tab stack, and finders skip offstage widgets. Also, the Ledger shows only the 5 newest receipts by date (`ledger_page.dart:186`), and the sample's date (20/12/2026) is older than the other test receipts. The store shows as "Itest Mart" (store label), which `textLike` already matches without case | The test opens the Ledger tab and looks for a `TransactionTile` with ITEST MART; if it is not among the 5, it opens See all and scrolls to it. The note says which list it was in |
| P2 save a receipt (9.64 s) | Test | `saveReview` waits up to 8 s for a "Possible duplicate" question **or** the review page being tappable again. For a new manual entry neither comes, so most runs waited out the 8 s, then the page pop, a 700 ms settle and the Ledger row | Timed from the tap on Save to the first `Repo.txns()` event that holds the new receipt (Firestore's local cache), checked every 16 ms. The listener is attached before the clock starts. The coin, the page pop and the Ledger row are after the clock and not timed; the row is still checked. A duplicate question fails the try instead of being timed. The notes column says exactly this |
| app start (cold), 0 of 3 | Test (runner) | `flutter drive` stops **and uninstalls** the app when it ends (unless `--keep-app-running`). `-ColdStart` then ran `adb install -r` with its output thrown away (`Out-Null`). On this Xiaomi phone an install over USB is refused (`INSTALL_FAILED_USER_RESTRICTED`) until "Install via USB" is on and the prompt on the phone is accepted. After the run, `pm list packages` showed no `my.keihi.app`, so every `am start -W` failed and gave no TotalTime | `run_tests.ps1` checks the build, checks the install output for `Success` (one retry after 15 s, with a message to accept the prompt on the phone), and checks `pm path`. Any failure (build, install, or an `am start` with no TotalTime) is written in the row's notes column, with the adb message |

## Second run: notes

- **The F01 to F03 rows above replace the first run's verdict for them.** The first run also had the missing test keyboard; that fix was needed, but it hid this second cause.
- **The Stagger fix changes app code**, which the testing tasks otherwise avoid. It is a real bug fix (small, one line), not a test hook. Every list that uses `Stagger` now keeps its children's state after the entrance animation; nothing else changes on screen, because at the end the wrapper shows the child at full opacity and no offset.
- **P3 open the ledger**: in the second run, tries 2 and 4 failed with no `TransactionTile` in the full list within 20 s; tries 1, 3 and 5 were clean. Not looked into here; if it repeats, check whether the list was still loading after a restart.

## Second run: decisions (ambiguous, simplest option taken)

- P2 stops at the receipt in Firestore's local cache (the task allowed this or the Ledger row). It's the save itself, without any screen animation, and it doesn't depend on which tab is shown.
- P2's poll step is 16 ms (one frame), under the 50 ms the task asked for.
- `-ColdStart` doesn't pass `--keep-app-running` to `flutter drive`, because that would leave the test build running. It installs the profile APK again instead.
