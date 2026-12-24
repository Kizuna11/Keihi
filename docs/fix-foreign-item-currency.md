# Fix: item prices on foreign-currency receipts

Branch `fix/foreign-item-currency` (from `fix/home-profile-polish`).

## The bug
Item prices are stored in the receipt's original currency, but the review and Edit Transaction screens formatted them with `formatMoney`. A JPY 610 receipt (rate 0.025806, total RM 15.74) showed the item as "RM 610.00" and "Items add up to RM 610.00".

## What changed (display only; nothing stored changes)
- `formatItemRm(original, currency, rate)` in `lib/models/currency.dart`: RM at the rate for a foreign receipt, `formatMoney` for an RM receipt, and the original ("JPY 610") when a foreign receipt has no rate yet, so an unconverted number is never labelled RM.
- Items card (`ItemList`, `_ItemTile` in `review_sections.dart`, with new `currency` and `fxRate` parameters, defaulting to the home currency and null):
  - Each item shows its price in RM (bold, as before) with the original in small grey text underneath. The crossed-out price before a discount and the "Discount -RM x.xx" line are converted the same way.
  - "Items add up to RM 15.74 (JPY 610)". The sum of the original prices is converted once, so it never drifts by a sen from rounded lines.
- `ReliefSummary` gets the same parameters: "Tax relief items: RM x.xx (JPY y)".
- Item sheet (`item_dialog.dart`): on a foreign receipt the price is typed in the original currency, labelled "Price (JPY)", with an "about RM x.xx" hint that updates as you type (`aboutRm`). The discount field is prefixed with the currency code instead of RM.
- `review_page.dart` passes the receipt's currency and the live rate (`_fx.rateValue`) to the items card, the relief summary, the item sheet, the validator and the checks card. Editing the rate, the original amount or the RM total (which works out the rate) rebuilds the page, so the item RM values follow.
- `receipt_validator.dart`: `validateReceipt` takes `currency` (default home). The messages name it ("Items add up to JPY 610 but the total is JPY 650."). The arithmetic and tolerances are unchanged. The review page already compares items with the original total on a foreign receipt, so items that equal the original total give no warning (tested).
- `receipt_checks_card.dart`: the "AI / Total row" pick chips showed the original totals with RM; they now name the currency (`currency` parameter).

## Checked, no change needed
- `relief_summary.dart` (year summary and PDF): rows already use `Txn.rmOf` for the RM amount, and the "Paid in" column shows the original and the rate.
- Tax relief page, relief card and the transactions page's relief line: they use `rmOf` / `Txn.reliefTotal`.
- Ask Keihi summaries: they use `rmOf`.
- Share: only shares the receipt file, no amounts in text.
- `receipt_paper.dart`: left as it is on purpose (the faithful copy of the receipt, "JPY 610" per line).

## Choices made (the task said to pick the simplest option)
- Secondary text uses `onSurfaceVariant` (grey that still reads 4.5:1), not `outline`, which is too faint for small text.
- A discounted foreign item needs three lines on the right (crossed-out, paid, original), but ListTile allows only 48 dp there. The trailing column is wrapped in `FittedBox(scaleDown)`, which does nothing when the lines fit, so RM receipts look the same.
- No rate yet on a foreign receipt: amounts show in the original currency only, with no "(…)" secondary text.
- The validator formats original amounts with `formatOriginal` (no decimals for JPY, KRW, IDR and VND).

## Files touched
- `lib/models/currency.dart`
- `lib/screens/scan/review_sections.dart`
- `lib/screens/scan/review_page.dart`
- `lib/screens/scan/item_dialog.dart`
- `lib/screens/scan/receipt_checks_card.dart`
- `lib/services/receipt_validator.dart`
- `test/foreign_item_currency_test.dart` (new, 14 tests)
- `CLAUDE.md` (one line), this file

## Tests
`flutter analyze`: no issues. `flutter test`: 833 passed (819 before, no test removed).
