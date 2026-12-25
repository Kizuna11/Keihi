Read CLAUDE.md first. Work from the local code. Do NOT pull or fetch from GitHub. Start with git status
and a new branch: git checkout -b feat/fx-rates. Run flutter analyze and flutter test for a baseline.

GOAL: Sync foreign exchange rates for foreign-currency receipts. First check whether the multi-currency
step already exists (fields currency, originalAmount, fxRate, and the review-screen rate row). If it
exists, build on it. If not, add it exactly as described below. NO change to scanning, OCR, Gemini
logic, validation, totals, or Firestore rules for existing data. Every new Firestore field is optional
with a safe default (missing currency = MYR).

DATA RULE: the existing `amount` field STAYS the RM value, so every total, chart, tax figure and export
keeps working untouched. Foreign receipts add currency (ISO code), originalAmount and fxRate (RM per
1 unit), plus optional fxRateDate and fxRateSource (text).

RATE SERVICE (lib/services/fx_service.dart, one-line comment at the top):
- Use the free Frankfurter API, no API key: base https://api.frankfurter.dev/v2 . Before coding the
  parser, check the real response shape with a request or its OpenAPI document at
  https://api.frankfurter.dev/v2/openapi.json (single pair: /v2/rate/USD/MYR, a date with the date
  parameter, a source with providers=BNM). Prefer Bank Negara Malaysia rates (providers=BNM) and
  fall back to the default blended rate if BNM has no rate for that currency or date. Record which one
  was used in fxRateSource.
- Method: Future<FxRate?> getRate(String currency, DateTime date) returning rate (RM per 1 unit),
  the date the rate applies to, and the source. Weekends and holidays: use the nearest earlier
  published rate. Never call the API for MYR.
- Cache rates on the device (the existing local storage or shared preferences) keyed by
  currency + date, valid for that date forever (a past date's rate does not change), and for today's
  rate about 12 hours. Add a short timeout (about 6 seconds). On any error, return the most recent
  cached rate for that currency if there is one, otherwise null.
- No API key anywhere. Do not add a package if dart:io or an already-installed package can do the
  request; if you must add `http`, tell me why first.

REVIEW SCREEN: when the detected or chosen currency is not MYR:
- Fetch the rate for the receipt date in the background (never block the screen), show a skeleton
  chip while loading, then "Original: USD 12.00, rate 4.42, RM 53.04" with the source and date
  ("BNM, 7 Dec 2026"). The rate field stays editable and the RM amount updates when I edit the rate
  or the original amount. If the rate is null (offline), show "No rate available. Enter one" and let
  me save with a typed rate. Remember the last typed rate per currency on the device.
- Show a short note: "Card and e-wallet charges add the bank's margin. For tax claims, enter the RM
  amount that was actually charged." Editing the RM amount directly must work and must update fxRate
  (rate = RM / original).
- Changing the receipt date refreshes the rate (unless I edited it by hand).

RECEIPT ROWS AND DETAIL: show the original amount in a smaller line under the RM amount, and the rate
used on the detail screen. Exports (CSV and PDF) include currency, originalAmount, fxRate, fxRateDate.

PRIVACY SCREEN: add one plain sentence: "For foreign receipts, Keihi asks a public exchange-rate service
for the rate. Only the currency and the date are sent."

TESTS: the service with a fake HTTP client (success, weekend fallback, timeout returning cached, no
cache returns null), cache expiry for today versus a past date, RM/original/rate recalculation both
directions, old receipts without the fields totalling correctly, and a USD receipt contributing only
its RM amount to every total.

RULES: one commit per step, run flutter analyze and flutter test after each, add a one-line comment at
the top of new files, update docs/features.md and CLAUDE.md briefly, never push or merge without asking
me.

WHEN FINISHED GIVE ME: files changed, test results vs baseline, and phone test steps: scan or add a USD
receipt dated today and one dated last month (different rates), turn on airplane mode and add another
(cached or typed rate), edit the rate by hand, edit the RM amount directly, delete and undo, and
check the dashboard total, charts and tax figures include only the RM amount. Then merge commands.
