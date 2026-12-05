# Keihi

Keihi (経費, "expenses") is a Flutter app for tracking spending from printed receipts. You photograph a receipt, the text is read on the device, Gemini pulls out the store, date, total and a category, and you check the result before it is saved to your own ledger in Firebase.

The app is written for Malaysian receipts, so amounts are shown in RM (MYR).

## Features

- **Account login.** You register and log in with email and password (Firebase Auth). Mistakes such as a wrong password or unknown email are shown under the field. "Forgot password?" sends a Firebase reset link by email, and Profile > Change password sets a new one after checking the current password.
- **Receipt scanning.** You take a photo or pick one from the gallery. Google ML Kit reads the text on the device, and the app rebuilds it row by row so each label (TOTAL, SUBTOTAL, CASH) stays next to its amount.
- **Receipt check.** Gemini first decides whether the image is a receipt (printed, handwritten or a digital e-receipt). For anything else, such as a selfie, food, a menu or a chat screenshot, the app shows "Invalid image" with the reason and offers to scan again or upload another. Without Gemini, an offline check looks for prices and receipt wording.
- **AI parsing.** Gemini gets both the receipt photo and the OCR text, with instructions tuned for Malaysian receipts and a fixed JSON schema. It returns the store name, date, total, payment method (cash, card, Touch 'n Go eWallet, DuitNow QR, GrabPay, Boost, ShopeePay, online banking), receipt number, service charge, discount, line items (each tagged with a YA 2026 tax relief where it qualifies), and a category. The total is checked against subtotal, rounding and payment lines, and the review screen shows the printed row it came from, with a warning if that amount is not in the OCR text. Gemini picks one of your categories or suggests a new one (for example Groceries, Petrol or Bills), and you can keep it, pick another, or create your own. If the Gemini call fails, a fallback takes the first row as the store and the amount on the GRAND TOTAL or TOTAL row (skipping subtotal, cash and change), and the category is set to Others.
- **Review before saving.** Shows the receipt photo and whether the details came from AI or the fallback. You can edit the store, total, date, category, payment method and line items. The receipt number, service charge and discount are not shown but are still saved; the receipt number is used for the duplicate check. Tap any saved transaction to edit or delete it later. Before saving, the app warns you about duplicates: the same store and receipt number, or (without a receipt number) the same store, date and amount.
- **Ledger dashboard.** Pick any month with the arrows or the month picker. Shows that month's total against your budget, stat cards (today and the last 7 days for the current month, the highest day for past months, plus the daily average and tax relief items), a category breakdown, a tax relief summary for the year, the month's transactions, and a bar chart of daily spending. Tap the total card to open the transactions list, which filters by month (or all time) and category and shows the total for the filter. Swipe a transaction to delete it, with undo.
- **Tax relief (LHDN, YA 2026).** Items are tagged with reliefs such as Lifestyle, Sports, Medical, Childcare, Education, Tourism and EV & home. The Tax relief page lists the tagged items for each relief against its yearly limit. Tag or untag any item on the review screen. Parents' medical bills are only tagged by hand. Limits are in `kReliefs` in `lib/models.dart`.
- **Profile.** Set your name, profile picture and monthly budget. Choose light, dark or system theme and an accent colour. Log out, or delete your account and all its data. The profile picture is stored as a small base64 image in the Firestore profile, because Firebase Storage needs the paid Blaze plan.
- **Offline saving.** Saves go to Firestore's local cache and sync when the device is back online.

## Project layout

```
lib/
  main.dart       App entry point, Firebase init, login/home switch on auth state
  models.dart     Txn model, the category list (kCategories) and YA 2026 tax reliefs (kReliefs)
  services.dart   OcrService (ML Kit), GeminiService (parsing + fallback), Repo (Firestore)
  memory.dart     StoreMemory: what the app learns per store from saved receipts, and how it is applied
  screens.dart    Login, HomeShell (bottom nav), Ledger, Scan, Review and Profile screens
android/          Android host project (the only platform set up so far)
```

The `UCxx` comments in the code point to the use cases in the project design (for example, UC05 is OCR and UC06 is categorisation).

## Prerequisites

- Flutter SDK with Dart `^3.13.5` (see `pubspec.yaml`)
- Android SDK and an Android device or emulator. ML Kit needs a real device or a Google Play emulator image.
- A Firebase project with **Email/Password** sign-in, **Cloud Firestore**, and **AI Logic** (Gemini Developer API) turned on
- The FlutterFire CLI: `dart pub global activate flutterfire_cli`

## Setup

1. **Install dependencies**

   ```sh
   flutter pub get
   ```

2. **Connect Firebase.** The file `lib/firebase_options.dart` is not in the repo, so the app will not compile until you generate it:

   ```sh
   flutterfire configure --platforms=android
   ```

   This command creates `lib/firebase_options.dart` and `android/app/google-services.json`, and adds the Google Services Gradle plugin.

3. **Add Firestore security rules** so each user can only read and write their own data:

   ```
   rules_version = '2';
   service cloud.firestore {
     match /databases/{db}/documents {
       match /users/{uid}/{document=**} {
         allow read, write: if request.auth != null && request.auth.uid == uid;
       }
     }
   }
   ```

4. **Run the app:**

   ```sh
   flutter run
   ```

   Gemini is called through Firebase AI Logic, so the app needs no API key. If AI Logic isn't enabled or the call fails, parsing uses the regex fallback, which only finds the store and total.

## Configuration

| Setting | Where | Notes |
| --- | --- | --- |
| Gemini models | `kGeminiModels` in `lib/services/gemini_service.dart` | Ordered list tried one after another (see [AI model chain](#ai-model-chain)). Confirm each name in the Firebase console (AI Logic). |
| Optional Groq step | `kUseGroq` in `lib/services/groq_service.dart` | Off by default. See [Optional Groq step](#optional-groq-step). |
| App icon | `assets/icon/icon.png`, then `dart run flutter_launcher_icons` | 1024×1024 PNG. Settings are in `pubspec.yaml`. |
| Built-in categories | `kCategories` in `lib/models.dart` | Users can add more in the app. Icons for common names are in `_catIcons` in `lib/screens.dart`. |
| Payment methods | `kPayments` in `lib/models.dart` | Gemini can only return these (or Unknown). |
| Tax reliefs | `kReliefs` and `kReliefYear` in `lib/models.dart` | Update the limits and descriptions each year from LHDN. Gemini is told what each relief covers. |
| Gemini instructions | `_instructions` in `lib/services.dart` | Plain-English rules and examples. Rebuild the APK after editing. |

### AI model chain

Each receipt is sent to the models in `kGeminiModels`, in order, with the same instructions and JSON schema:

- The app moves on to the next model when a model returns 429 (quota), 503 (overloaded), times out (45 s), replies with something that is not a JSON object, or says the model name was not found.
- Any other error (for example a bad request or an image the API rejects) stops the chain and the offline regex fallback is used.
- The last model that worked is tried first on the next scan (for the rest of the app session). A model that returned 429 is skipped for 60 seconds.
- If every model fails, the regex fallback fills in what it can and the review screen says "AI is busy, please try again or edit manually."
- The review screen shows the source of the details: the model name, or `fallback`.

### Scanning and scan quality

"Scan receipt" opens Google's ML Kit document scanner (`lib/services/document_capture.dart`), which finds the receipt's edges, crops it, straightens it and cleans it up. If the scanner can't run on a phone (for example without Google Play services), the app uses the plain camera instead. "Choose from gallery" still uses the image picker.

After OCR and before any AI call, `checkScanQuality` in `lib/services/scan_quality.dart` looks for: too little text, no prices, a photo that is too dark, and a blurry photo. If something looks wrong, a dialog explains why and offers **Retake** or **Use anyway**. The thresholds are named constants at the top of that file:

| Constant | Default | Meaning |
| --- | --- | --- |
| `kMinTextChars` / `kMinTextLines` | 40 / 3 | Less text than this counts as "too little text". |
| `kMinBrightness` | 60 | Average brightness (0 to 255) of a 400 px greyscale copy. Below it the photo is "too dark". |
| `kMinSharpness` | 60 | Variance of the Laplacian on the same copy. Below it the photo is "blurry". |
| `kMinOcrConfidence` | 0.5 | Average ML Kit line confidence. Below it the photo is "blurry". |
| `kTrustOcrConfidence` | 0.85 | With enough text, prices and at least this confidence, the brightness and sharpness checks are skipped. |

To tune them, scan a set of good and bad receipts and adjust until good receipts pass and bad ones are caught.

### Number checks

`validateReceipt` in `lib/services/receipt_validator.dart` checks that the items, subtotal, service charge, tax, discount and total add up, allowing for Malaysian 5-sen rounding. The subtotal and tax are read from the OCR text, because the Gemini schema has no fields for them. The review screen shows any warnings in a "Check the numbers" card. If the AI's total and the receipt's total row disagree, the card shows both and you can pick one with a tap. Warnings never stop you saving.

### Optional image enhancement

`const kEnhanceImage = false;` in `lib/services/image_enhance.dart`. When true, OCR reads a greyscale, contrast-stretched copy of the photo (Gemini still gets the original). To decide whether to switch it on:

1. Save 10 to 20 receipt photos to the phone's gallery, including faded, dark and crumpled ones.
2. With the flag off, add each one with "Choose from gallery" and note the result: any quality dialog, the total and store on the review screen, and any "Check the numbers" warnings. Press Discard instead of saving.
3. Set the flag to true, run `flutter run` again (a hot restart is enough), and repeat with the same photos.
4. Keep the flag on only if more receipts come out right with it on.

### Optional Groq step

When every Gemini model is busy, the app can try one Groq model before the regex fallback. It is off by default.

1. Set `const kUseGroq = true;` in `lib/services/groq_service.dart`, and check `kGroqModel` against the [Groq model list](https://console.groq.com/docs/models).
2. Pass the key at build time. Never write it in the source or commit it:

   ```
   flutter run --dart-define=GROQ_API_KEY=your_key
   flutter build apk --dart-define=GROQ_API_KEY=your_key
   ```

If the key is empty, the step is skipped. Groq gets the OCR text only, not the photo.

**Security:** a key passed with `--dart-define` is compiled into the APK, and anyone with the APK can extract it. Use this for demos only. A production app needs a backend (for example a Cloud Function) that keeps the key and calls Groq for the app.

## Data model

The data lives in Firestore:

```
users/{uid}
  name: string
  currency: "MYR"
  monthlyBudget: number
  photo: string          (base64 JPEG, max 256 px; "" when removed)
  themeMode: string      ("system", "light" or "dark")
  themeColor: string     (a key of kThemeColors)
  customCategories: string[]  (added by the user or accepted from Gemini)

users/{uid}/transactions/{id}
  store: string
  amount: number
  date: timestamp        (time is set to midnight)
  category: string       (one of kCategories)
  rawText: string        (full OCR output)
  payment: string        (one of kPayments, or "")
  receiptNo: string
  serviceCharge, discount: number | null   (older documents may still have tax, the SST amount)
  items: [{name, qty, price, relief}]  (price is the line total; relief is a kReliefs key or "")
  createdAt: timestamp   (server time)

users/{uid}/stores/{storeKey(detected name)}
  from: string           (store name as Gemini or the fallback read it)
  to: string             (the name the user corrected it to; "" if they kept it)
  category: string       (the category last saved for this store)
  payment: string        (the payment method last saved)
  totalLabel: string     (words of the printed row that held the saved total, e.g. "NETT AMT")
  items: {itemKey: {n: name, r: relief}}  (the user's tax relief choice per item; r "" = none)
  scans: number          (receipts saved from scans)
  updatedAt: timestamp
```

**Learning from saved receipts.** Gemini itself is not trained. Instead, each time a receipt is saved, `Repo.remember` stores the user's choices for that store (above). On the next scan from the same store, `applyMemory` in `lib/memory.dart` fills in the remembered category, the payment method (only if the receipt doesn't print one), the amount on the remembered total row, and the item tax relief tags, and the review screen marks those fields "From your past receipts". The 30 most recent stores are also sent to Gemini as examples (`memoryHints`). Users can forget one store or everything in Profile > Learned stores.

## Development

```sh
flutter analyze      # lints (flutter_lints)
flutter test         # tests in test/ (parsing and store memory)
flutter build appbundle --release   # needs android/key.properties for signing
```
