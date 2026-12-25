Read CLAUDE.md first. Work from the local code. Do NOT pull or fetch from GitHub. Start with git status
and a new branch: git checkout -b feat/fx-converter. Run flutter analyze and flutter test for a
baseline. This builds on the FX rate service (lib/services/fx_service.dart). If it does not exist yet,
stop and tell me to run the FX rates prompt first (docs/prompts/fx-rates.md).

GOAL: Replace the "Budget" quick-action tile on the Ledger home with a "Currency" tile that opens a
currency converter screen, like the converter in a mobile wallet app. NO change to scanning, OCR,
Gemini logic, validation, totals, or Firestore data and rules. No new packages.

1. HOME TILE
   - Replace the Budget tile with "Currency" (Icons.currency_exchange_rounded). Keep the four tiles
     opening four different places, and keep the existing tile style and press feedback.
   - Keep the budget reachable: tapping the budget ring or the "Budget RM ..." line on the home header
     opens the budgets screen (if it is not already wired that way), and Settings > Budget and
     currency still works. Make sure there is exactly one home entry for it and no duplicate control.

2. CONVERTER SCREEN (follow the existing screen structure and folders)
   - Large title "Currency converter" and a subtitle "Rates are a guide, not what your bank charges."
   - Two rows: "From" and "To". Each shows a flag-style badge (use the currency code in a circle, no
     flag images or new assets), the code, the currency name, and an amount. The top amount is an
     input (numeric keyboard, up to 2 decimals); the bottom amount is read-only and updates as I type
     (debounced about 300 ms). Default pair: my last used currency to MYR (first time: USD to MYR).
   - A swap button between the rows that swaps the currencies with a short spring rotation (reduce
     animations: instant).
   - Tapping a currency opens a bottom sheet with a search box, a "Recent" group (last 5 used, saved
     on the device), a "Popular" group (USD, SGD, EUR, GBP, JPY, THB, IDR, CNY, AUD, KRW, INR, HKD)
     and then all supported currencies from the service. Always keep MYR available.
   - Under the rows show the rate line "1 USD = RM 4.42" and the source and date ("BNM, 7 Dec 2026")
     using fxRateSource and the date from FxService, and a "Last updated" note when the rate came
     from the cache. A small refresh button fetches the latest rate.
   - Offline or failure: use the cached rate if there is one and say "Offline. Using the rate from
     <date>"; if there is none, show a friendly empty state with the mascot and "Connect to the
     internet to get a rate". Never crash and never block typing.
   - Primary action: an accent-filled button "Add as expense" that opens the existing add-expense
     screen pre-filled with the foreign currency, the original amount and the rate (it must reuse the
     existing multi-currency fields and flow; do not create receipts directly). Secondary tonal
     buttons: "Copy result" and "Reset".
   - Do not store anything in Firestore. The only things remembered are the last pair and the recent
     currencies, stored on the device.

3. QUALITY
   - Works in light and dark mode, every accent colour, the largest text size, "reduce animations"
     on, 48 dp touch targets, Semantics labels (read the result aloud as "100 US dollars is 442
     ringgit"), and the shared bottom-inset helper. Use the existing theme tokens, AmountText (if it
     exists), skeleton and empty-state widgets, and the three-colour rules if they have been applied.
   - Show the privacy line already added for exchange rates on the Privacy screen (only the currency
     and the date are sent); the converter sends nothing else.

TESTS: conversion maths and rounding (2 decimals, large and tiny amounts, zero and empty input),
the swap, recent-currency storage (max 5, no duplicates), offline with and without a cached rate
(fake service), and that the four home tiles have distinct targets.

RULES: one commit per step, run flutter analyze and flutter test after each, add a one-line comment at
the top of new files, update docs/features.md and CLAUDE.md briefly, never push or merge without asking
me.

WHEN FINISHED GIVE ME: files changed, test results vs baseline, and phone test steps: open the tile,
type amounts, swap, search and pick a currency, check the rate source and date, airplane mode with and
without a cached rate, "Add as expense" and check the receipt keeps the right rate and only its RM
amount counts in totals, tap the budget ring to open budgets, light and dark mode, the largest text
size. Then merge commands.
