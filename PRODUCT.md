# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Users
Malaysian university students and young adults who want to know where their money goes without keeping a
spreadsheet. They use Keihi on their phone, often right after paying: at a mamak stall, a convenience store,
a petrol station or at home with a pile of receipts.

## Product Purpose
Keihi is a receipt-scanning expense ledger. The user scans a printed receipt (or picks a photo or an
e-receipt PDF); on-device OCR and Gemini fill in the store, date, total, category, payment method and items;
the user checks the details and saves. The ledger then shows the month's spending against a budget, by day
and by category, and which items may count for LHDN tax relief. Success means a receipt is saved correctly
in under a minute and the monthly total can be trusted.

## Positioning
Built for Malaysia: amounts in RM, Malaysian payment methods (Touch 'n Go eWallet, DuitNow QR, GrabPay,
Boost, ShopeePay), LHDN tax relief tagging per item, and a store memory that learns how the user corrects
each store's receipts.

## Operating Context
- Final year project, one developer, tested on a real Android phone.
- Flutter, Material 3, Firebase Auth, Cloud Firestore, Google ML Kit OCR, Gemini through Firebase AI Logic.
- Light and dark themes, plus a user-chosen accent colour (kThemeColors).
- Receipt photos and PDFs stay on the phone; only the saved details go to Firestore.

## Capabilities and Constraints
- Scan (document scanner), gallery import, PDF import, manual "Add expense".
- Review screen with number checks, AI source label, AI feedback, duplicate check, "Save and check later".
- Ledger dashboard, transactions list with filters, tax relief page, profile and settings.
- Design work must not change behaviour, data, validation or any existing label, warning, button or setting.

## Brand Commitments
- Name: Keihi. App icon: a white winking face on a yellow background with a charcoal outline.
- Brand colours: yellow #FDC93A (gradient #FFE45A to #FDB92A), charcoal #3F3D3B, off-white #FDFDFB,
  coin gold #F7B500. Dark text on yellow.
- Voice: calm, clear, trustworthy; plain English, no jargon.

## Product Principles
- The number the user came for comes first (the month total, the receipt total).
- The AI helps, the user decides: every AI-filled value is visible and editable before saving.
- Warnings explain and never block saving.
- Private by default: say clearly what leaves the phone.

## Accessibility & Inclusion
Works at the largest Android font size, in light and dark mode and with every accent colour; touch targets
at least 48 dp; text contrast at least 4.5:1 (3:1 for large text).
