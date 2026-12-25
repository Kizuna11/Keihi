# Testing Keihi

One command runs everything:

```powershell
.\scripts\run_tests.ps1
```

It runs `flutter analyze`, then `flutter test` (unit and widget tests in `test/`), then the integration tests on the phone connected over USB. At the end it prints the functional results, the timings and a summary table. The integration tests write two files you can paste into the report:

- `integration_test/results/functional.csv`: `id,name,result,notes` for F01 to F30.
- `integration_test/results/performance.csv`: `action,run1,run2,run3,average,notes`, in seconds.

A third file, `run.json`, records when the run started, whether the network and the test account were available, and the details of any failure. Results are not committed; only `integration_test/results/README.md` is.

Options:

| Command | What it does |
|---|---|
| `.\scripts\run_tests.ps1` | All three steps, on the first phone `adb devices` lists |
| `.\scripts\run_tests.ps1 -Device R58M123ABC` | A specific phone (its id from `adb devices`) |
| `.\scripts\run_tests.ps1 -SkipIntegration` | Analyze and unit/widget tests only (no phone needed) |
| `.\scripts\run_tests.ps1 -Mode debug` | Integration tests in debug mode (timings are slower than profile) |
| `.\scripts\run_tests.ps1 -Cases F01,F07,P2` | Only these integration cases (F01 to F30, P1 to P5). Skips analyze and flutter test. Their rows replace the old ones in the CSV files; the other rows stay |
| `.\scripts\run_tests.ps1 -ColdStart` | Also a true cold start: installs a profile build of the app and starts it 3 times from stopped (see Performance) |

To re-run only some cases, for example after fixing them:

```powershell
.\scripts\run_tests.ps1 -Cases F01,F07,P2
```

Under the hood the case list goes to the app as `--dart-define=CASES=F01,F07,P2` (in the same temporary defines file as the account). `selected()` in `integration_test/support/harness.dart` skips every other case.

If PowerShell refuses to run scripts, use `powershell -ExecutionPolicy Bypass -File .\scripts\run_tests.ps1`.

## The test account

The integration tests sign in to a **dedicated test account**, never your own. Create one once: register in the app with an email you use only for testing, or let the first run create it (it registers the account if it does not exist yet).

Give the account to the runner in one of two ways:

- Set environment variables first: `$env:TEST_EMAIL = 'keihi.test@example.com'; $env:TEST_PASSWORD = '...'`
- Or leave them unset, and the script asks for them (the password is typed hidden).

The script writes them to a temporary `--dart-define-from-file` JSON file in `%TEMP%` and deletes it as soon as `flutter drive` ends. They are never hardcoded and never committed. Without them, every case that needs the account is recorded as SKIP.

Everything the tests save is named `ITEST ...` and is deleted at the start and at the end of each run, together with the learned stores of those names. Before the run the tests save the account's budgets and theme, and put them back afterwards.

## Running on your phone over USB

1. On the phone, turn on Developer options (Settings > About phone, tap Build number 7 times), then turn on **USB debugging**.
2. Connect the phone with a USB cable and accept the "Allow USB debugging?" prompt (tick Always allow).
3. Check that it is listed: `D:\dev\Android\Sdk\platform-tools\adb.exe devices` should show the phone's id followed by `device`.
4. Keep the phone unlocked with the screen on (a test run takes about 10 to 15 minutes), on Wi-Fi.
5. Run `.\scripts\run_tests.ps1`.

On Xiaomi, Redmi and POCO phones (MIUI / HyperOS), also turn on **Install via USB** in Developer options and accept the install prompt on the phone. Otherwise the install fails with `INSTALL_FAILED_USER_RESTRICTED`.

The script sets `ANDROID_HOME=D:\dev\Android\Sdk` and `GRADLE_USER_HOME=D:\dev\gradle` if they are not set. It grants the notification permission (`pm grant my.keihi.app android.permission.POST_NOTIFICATIONS`) so that the warranty reminder (F19) can be scheduled. That only works once the app is installed, so on the very first run F19 may fail; run the script again.

The integration tests run in **profile** mode by default, so the timings are close to a release build. The command the script runs is:

```powershell
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart --profile -d <phone id> --dart-define-from-file=<temp file>
```

## How the integration tests work

- `integration_test/app_test.dart`: the cases F01 to F30 and the timings P1 to P5. Each case starts the real app (`KeihiApp`, as `main()` does) with real Firebase Auth, Firestore, ML Kit and Gemini.
- `integration_test/support/harness.dart`:
  - Test mode, the test account and clean-up.
  - `waitFor` / `tapOn` / `scrollTo`, which wait on the live app rather than using `pumpAndSettle`, since the app's looping animations never settle.
  - The PASS/FAIL records, and `timed(action, () async {...})`, which runs an action 3 times and records the seconds.
- `integration_test/support/flows.dart`: scan from the gallery, review, manual entry, save and discard.
- `integration_test/fixtures/`: sample images (two printed receipts and a picture with no text), drawn by `dart run tool/make_fixtures.dart`. The same images are embedded in `fixtures.g.dart` and written to a temporary file on the phone. That way nothing is added to the app's assets.
- `test_driver/integration_test.dart`: the host side. It waits for the run and writes the CSV files, even when some cases fail.

A case that fails is recorded as FAIL in `notes`, with the first line of the error and the test file and line where it failed. The other cases still run. If the test account can't sign in, every case that needs it is a FAIL saying so, rather than a run that silently did nothing. The first phone run's failures and their causes are in `docs/test-triage.md`.

The tests install Flutter's test keyboard at the start of every case (`useTestKeyboard`). The integration binding leaves typing to the phone's own keyboard, and in profile mode `enterText` would then type into nothing without an error.

If the network can't be reached (`firestore.googleapis.com` does not resolve), every case that needs it is recorded as **SKIP** with the note "network unreachable", and the console says so. F11, F26 and F27 do not need the network.

### Test mode (nothing touches real data)

These fakes live in the test code only. The app's own code and behaviour are unchanged.

| What | How |
|---|---|
| Gallery picker | `ImagePickerPlatform.instance = FixturePicker()` returns a fixture image. "Choose from gallery" then runs the real OCR, quality check, Gemini and review, as for a photo picked by hand |
| Feedback and the short test | `UserTesting.instance` sends to a list in the test, never to the `userTesting` research collection, and keeps tester state in memory |
| App lock (F21) | A test `AppLock` whose fingerprint prompt always says yes (the real prompt is a system dialog a test cannot tap), with a clock moved forward 31 s |
| Airplane mode (F10, F25) | `FirebaseFirestore.instance.disableNetwork()`, then `enableNetwork()` |
| First-run screens | The test account's profile gets `onboardingDone` and `privacyNoticeSeen`, so the intro and privacy notice don't cover the screens (both have widget tests) |

### Test hooks in the app

**None were needed.** No Keys were added to app widgets: every widget is found by its visible text, label, tooltip or type. If a later change needs one, add it here.

## Functional cases

F01 to F13 are the cases in the current report (section 4.8.1). F14 to F30 cover the features listed for section 4.1, in the same order.

| ID | Case | How it is tested | Expected |
|---|---|---|---|
| F01 | Register and log in | Logs out, types the test email and password, Log in. If the account doesn't exist yet, registers it through Register | Ledger opens |
| F02 | Wrong password | A wrong password | "Wrong email or password..." under the field |
| F03 | Reset password | Forgot password?, Send link | "Check your email" (a real email goes to the test account) |
| F04 | Scan with camera | **MANUAL** | Needs the real camera and document scanner; F05 runs the same OCR and AI |
| F05 | Upload from gallery | Scan > Choose from gallery with `receipt_mart.png` | Review screen with store ITEST MART and total 23.85 |
| F06 | Upload a non-receipt photo | `not_receipt.png` | "Invalid image" |
| F07 | Edit fields and save | Changes the category to Entertainment and adds a note, then Save | Saved with both, shown in the Ledger |
| F08 | Save the same receipt twice | Scans and saves the same receipt again | "Possible duplicate" |
| F09 | Delete and undo | Swipes a test receipt away, then Undo | Removed, then restored |
| F10 | Save in airplane mode | Firestore offline, Add expense, Save | Shown at once, synced when back online |
| F11 | Gemini unavailable | ML Kit OCR of `receipt_mart.png`, then the fallback parser | Store and total 23.85 found |
| F12 | Dashboard totals | Two test receipts added | Ledger month total equals the sum of this month's saved transactions |
| F13 | Scan the same store again | Saves the receipt as Transport, then scans it again | Transport already chosen |
| F14 | Set a monthly budget | Budgets: RM 500, Save budgets | Saved; the Ledger's budget line shows RM 500.00 |
| F15 | Budget alert | Food budget RM 1 and an RM 5 Food receipt | "Food budget used up" card on the Ledger |
| F16 | Tax relief year summary | A Lifestyle-tagged item | Year summary lists Lifestyle, total ≥ RM 30 |
| F17 | Tax relief PDF export | Year summary open, the same PDF Export PDF makes | A valid PDF (`%PDF`); the share sheet itself is not tapped |
| F18 | Ask Keihi | "How much did I spend this month?" | An answer, no Retry |
| F19 | Warranty reminder | Add expense with Warranty 1 year | Saved with the date; reminder scheduled |
| F20 | Share to Keihi | A shared image handed over as Android's share sheet does | Review screen opens |
| F21 | App lock | Lock on, away 31 s, back | "Keihi is locked", then Unlock opens the app |
| F22 | Receipt in another currency | Add expense, JPY 610 at 0.025806 | Saved as JPY 610, RM 15.74 |
| F23 | Currency converter | 100 typed | A fetched rate (Copy result enabled) |
| F24 | Teach Keihi (learned stores) | A learned store, searched for | Listed in Learned stores |
| F25 | Offline ledger | The app opened again with Firestore offline | The ledger shows cached receipts |
| F26 | Share feedback | Share feedback screen (Settings > Help improve Keihi), Good, Send | Thank-you; sent to the test list |
| F27 | Short test: Next person | The questions answered, Next person | Response sent; tester cleared for the next person |
| F28 | Dark mode | Theme set to dark | The app is dark (put back after) |
| F29 | Monthly insights | The month's insight | Sentences written by the AI |
| F30 | Delete account | **MANUAL** | Never run automatically; test by hand on a spare account |

## Performance

`timed()` collects **3 clean runs** of each action.

- Each `run1`/`run2`/`run3` cell is one clean run in seconds.
- A try that fails writes no number, only a note in `notes` ("try 2 failed: ... at app_test.dart:..."). The app is then started again, and the action is tried up to 5 times in all.
- `average` is written only with 3 clean runs. With fewer, the timing is a failure.
- A run counts only once the app is back where the next run starts. Set-up (`prepare`), such as filling a form, is not timed.

| Action | Timed from, to |
|---|---|
| scan to review | Tap Choose from gallery (a fixture returned at once), to the review screen (OCR, photo check, Gemini) |
| save a receipt | From the tap on Save on a filled Add expense form to the first `Repo.txns()` event holding the new receipt (Firestore's local cache), checked every 16 ms. The coin, the page pop and the Ledger row come after and are not timed (the row is still checked) |
| open the ledger | Tap See all on the Ledger, to the first row of the full list |
| app start (warm, in-process) | **Not a cold start.** Inside the running test, with the engine and Firebase already started: building the app, to the Ledger with its month total |
| app start (cold) | Only with `-ColdStart`: Android's `am start -W` **TotalTime**, from process start to the first frame, on a profile build of the real app started from stopped. The first frame is Keihi's start-up intro, which hands over to the Ledger within 1.5 s |
| Ask Keihi answer | Tap Send, to the answer. A failed answer (Retry) is a failed try |

`-ColdStart` leaves the profile build on the phone; install your release APK again afterwards. `flutter drive` uninstalls the app when it ends, so `-ColdStart` installs the profile APK again and checks the result. On a Xiaomi (MIUI) phone, turn on Developer options > "Install via USB" and accept the prompt on the phone; if the install still fails, the reason is written in the row's notes column and no time is recorded.

## Decisions (the task said to pick the simplest option)

- **F14 to F30**: section 4.1 of the report wasn't available here (in `psm2_ca23066.pdf`, 4.1 is the chapter introduction). The cases follow the list given in the task, in order: budgets, alerts, tax year summary, PDF, Ask Keihi, warranty, share to Keihi, app lock, foreign currency, converter, Teach Keihi, offline, feedback, next person and dark mode. That makes 15 of the 17 slots. F29 (monthly insights) fills one more, and F30 is delete account (manual). Renumber here and in `app_test.dart` if the report orders them differently.
- **F01**: the account already exists after the first run, so F01 normally tests log in. Register is tested once, when the account is new.
- **F04** is manual because the document scanner and camera are native screens a Flutter test cannot drive. The task feeds receipts through the gallery path instead.
- **F11**: Gemini can't be switched off from inside the app without changing app code. The test runs the fallback parser on ML Kit's real OCR text of the same receipt, which is what the scan does when every model fails.
- **F17** checks the PDF that Export PDF makes; the Android share sheet it opens is not automated.
- **F21** fakes the fingerprint prompt, a system dialog.
- **App start**: the in-test timing is labelled "warm, in-process", because the Flutter engine and Firebase are already running. The true cold start (`-ColdStart`) stops at Android's first frame, because measuring up to the Ledger would need a marker in the app. See `docs/test-triage.md`.
- **open the ledger** is timed as the full transactions list (See all), because the Ledger tab itself is already built behind the other tabs and switching to it is instant.
- **Dev dependencies added**: `integration_test` and `flutter_driver` (both part of the Flutter SDK), and `image_picker_platform_interface` (already in the app through `image_picker`; the tests use it to supply the fixture images).

## GitHub Actions

`.github/workflows/ci.yml` runs `flutter analyze` and `flutter test` on every push and pull request, with Flutter 3.47.7 stable. The integration tests need a phone and the test account, so they stay local.
