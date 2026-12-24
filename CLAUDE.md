# Keihi (project memory for Claude)

Keihi: an Android app that scans printed Malaysian receipts, tracks spending and finds tax relief items (FYP).

## Stack
- Flutter, Material 3, Figtree font; Android only (`android/`, no iOS/web).
- Firebase Auth (email and password), Cloud Firestore, ML Kit text recognition + document scanner (on-device OCR).
- Gemini through Firebase AI Logic (`firebase_ai`); `ModelChain` tries `kGeminiModels` in order, last working model first, quota-hit models cool down 60 s.
- Exchange rates: `fx_service.dart`, the free Frankfurter API (BNM first), no key, cached on the phone; only the currency and date are sent.
- Groq (`groq_service.dart`): off (`kUseGroq = false`); its key only comes from `--dart-define` at build time, never in source.

## Folder map (lib/)
- `main.dart`: start-up, theme, app lock, share intake, auth gate. `firebase_options.dart`: generated, don't edit.
- `models/`: `txn.dart` (receipt + items), `parsed_receipt.dart`, `constants.dart` (categories), `currency.dart`, `budgets.dart`, `relief.dart`.
- `memory/`: learned stores (`store_memory.dart`; `store_groups.dart` normalises and groups names).
- `services/repo.dart`: all Firestore reads and writes. `ocr_service`, `gemini_service`, `model_chain`, `receipt_fallback`, `receipt_validator`: the scan pipeline.
- `services/`: also reminders, recurring, insights, ask_keihi, app_lock, share_intake, device_store (device-only data), receipt_photos (photos stay on the phone).
- `screens/`: `home_shell.dart` (tabs Ledger / Scan / Profile), `ledger/`, `scan/` (scan + review), `profile/` (profile, settings, learned stores; the manager is only in Settings > Data and privacy, not on Profile), `ask/`, `auth/`, `onboarding/`, `converter/` (currency converter, the Ledger's Currency tile; the budget ring opens Budgets). Ledger tiles: Currency, Add expense, Tax relief, Feedback (Share feedback; Export when user testing is off), via `ledgerPageFor`; Ask Keihi is the bar only; the hero's one budget line (`BudgetLine`: left / budget, over, or Set a budget) opens Budgets; Export PDF is also in Tax relief > Year summary and Settings > Data and privacy.
- User testing (`config/feature_flags.dart` switches it off; Expert review only with `kEvaluatorMode`): Settings > Help improve Keihi (Share feedback, Take the short test; testers never see a code, About you is asked at the end), `screens/testing/`, scoring in `models/user_testing.dart`, all strings in `models/user_testing_text.dart`, `services/user_testing.dart`; top-level `userTesting` (create only, no uid or email; rules in `docs/user-testing-rules.md`, publish by hand).
- `theme/keihi_theme.dart`: all design tokens. `widgets/`: shared widgets. `utils/format.dart`: money and dates.

## Firestore
- Rules: `firestore.rules` (root). Each user's data is private: only `users/{uid}/...`, owner only. `reliefs/{year}`: read-only for signed-in users.
- `users/{uid}` profile: name, monthlyBudget, themeMode, themeColor, customCategories; optional photo (base64), textScale, uiStyle, onboardingDone, privacyNoticeSeen, categoryBudgets, budgetAlertsDismissed, insightDismissed, rawTextCleared.
- `users/{uid}/transactions`: store, amount (RM), date, category, payment, receiptNo, serviceCharge, discount, items[name, qty, price, relief; optional discount, reliefSource], source, note, needsReview, createdAt; optional aiFeedback, aiSource, warrantyUntil, currency, originalAmount, fxRate, fxRateDate (yyyy-MM-dd), fxRateSource (BNM / Blended / Typed).
- `users/{uid}/stores/{key}`: from, to, category, items, scans; optional aliases, notSame, updatedAt.
- `users/{uid}/insights/{yyyy-MM}`, `users/{uid}/recurringDismissed/{storeKey}`.

## Scan flow
- Photo: document scanner, gallery, share sheet or PDF; photo kept on the phone only.
- OCR: ML Kit text recognition on the device.
- AI: OCR text (+ image) to Gemini via `ModelChain`; if every model fails, `receipt_fallback` parses the OCR text (a PDF has none: the user types it in).
- Validation: `receipt_validator` checks items, charges and total add up; warnings shown.
- Review: `review_page.dart`, total first, Checks area, user edits.
- Save: `Repo.add`, then `Repo.remember` updates the learned store (not for manual entries).
- Item prices are stored in the receipt's original currency; on foreign receipts display them converted with formatItemRm and show the original as secondary text. Never format them with formatMoney directly.

## Design rules
- Palette: surface (off-white #FDFDFB / dark #1C1B1A), ink (charcoal #3F3D3B), accent (yellow #FDC93A, amber text in light mode). Tokens in `theme/keihi_theme.dart` (`KeihiColors`, `Space`, `Radii`, `Shadows`, `Motion`); see `docs/design.md`.
- Category colours and icons: `theme/category_style.dart` (`categoryColorOf`, `categoryIcon`, light and dark variants); widgets `CategoryIcon`, `CategoryAvatar` in `widgets/category_style.dart`.
- Bottom inset: `navBottomInset(context)` in `widgets/floating_nav.dart` on every tab page.
- Motion: `Motion.short/medium`, `Springs.snappy`, `Stagger`, `PressScale`, `FadeSwitcher` in `widgets/motion.dart`.
- Reduce animations: check `MediaQuery.disableAnimationsOf(context)` and show the final state at once.
- 48 dp touch targets, largest text, light and dark, every accent.

## Commands
- `flutter pub get`, `flutter analyze`, `flutter test`. Don't run `dart format`.
- All tests: `.\scripts\run_tests.ps1` (analyze, unit/widget tests, then the integration tests F01-F30 and timings on the USB phone with a test account; results in `integration_test/results/*.csv`; `-SkipIntegration` without a phone, `-Cases F01,F07,P2` to re-run some); see `docs/testing.md` and `docs/test-triage.md`.
- Run: `flutter run` on the phone; APK: `ANDROID_HOME=/d/dev/Android/Sdk GRADLE_USER_HOME=/d/dev/gradle flutter build apk --release` (`build/app/outputs/flutter-apk/app-release.apk`).

## Working rules
- Work from the local code; never pull or fetch from GitHub.
- Start every task with `git status` and a new branch; one commit per step.
- Run `flutter analyze` and `flutter test` after each step.
- Never push or merge without asking.
- Every new Firestore field is optional with a safe default; never rename or remove fields.
- No new packages unless the task says so.
- A one-line comment at the top of every new file.

## Regression checklist
- Scan a normal receipt; edit and save; delete and undo.
- Open an old receipt; check the dashboard (Ledger) total.
- Log out and in; check a second account sees none of the first's data.

## Compact instructions
- When compacting, keep: current branch, finished and unfinished items, test status, decisions made, files changed.
- Drop file contents and command output.

## Progress files
- Long tasks keep progress in `docs/*-progress.md` (none yet). When resuming, read the progress file first.
