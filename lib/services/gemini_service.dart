// Gemini (through Firebase AI Logic) reads the receipt photo and OCR text into structured receipt data.
import 'dart:io';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';
import '../models/constants.dart';
import '../models/currency.dart';
import '../models/parsed_receipt.dart';
import '../models/relief.dart';
import '../models/txn.dart';
import 'groq_service.dart';
import 'model_chain.dart';
import 'receipt_fallback.dart';

/// AI models tried in order for each receipt (UC06). Confirm every name in the Firebase console
/// (AI Logic) or the Gemini API model list before a release. A wrong or retired name is skipped
/// (it returns "not found"), but it still costs one request per scan, so keep the list correct.
/// All models get the same prompt and JSON schema. Checked 2026-12-06: all three exist on the Gemini Developer API
/// (gemini-3.1-flash-lite shuts down 2027-05-07; gemini-3.8-flash is the newest stable Flash).
const kGeminiModels = ['gemini-3.5-flash-lite', 'gemini-3.6-flash', 'gemini-3.1-flash-lite'];

/// UC06: Gemini turns the receipt photo + OCR text into the receipt details, a category and tax relief tags.
/// Called through Firebase AI Logic, so no API key ships in the app.
class GeminiService {

  static final _instructions = '''
You extract data from photos of Malaysian printed receipts. You get the photo and the OCR text read from it.
The photo is the source of truth. The OCR text is rebuilt row by row, top to bottom, with the parts of one printed
row separated by spaces, so a label and its amount are usually on the same row. It can contain misread characters.

isReceipt: first decide whether the image is a receipt at all. Users sometimes pick a random photo by mistake.
- true: a printed or handwritten receipt, cash bill, tax invoice, utility or phone bill, payment slip, or a screenshot
  or photo of a digital receipt / e-receipt / order confirmation (Grab, Shopee, Lazada, foodpanda, online banking)
  that shows what was paid. A receipt that is crumpled, faded, partly cut off or photographed at an angle is still true.
- false: anything else, e.g. people, selfies, pets, food, scenery, a product or price tag, a restaurant menu, a flyer
  or advertisement, a chat screenshot, a document or letter, an ID card, a bank card, a QR code alone, a blank page,
  or an image too blurry or dark to tell what it is.
notReceiptReason: when isReceipt is false, one short sentence for the user saying what the image looks like,
e.g. "This looks like a photo of food, not a receipt." or "The image is too blurry to read." Empty when isReceipt is true.
When isReceipt is false, leave every other field empty or null and items as an empty list.

The user's past receipts: you may get a list of stores this user saved before, with the name they prefer, the
category they chose, how they last paid, which printed row held the real total, and their tax relief choices.
These are the user's own corrections, so when this receipt is from one of those stores, follow them
(use their store name spelling, their category, their total row, and their relief choice for the same items).
For other stores, use the list as examples of what this user prefers.

total: the most important field. It is the final amount the customer paid, as printed. Never convert currencies.
1. Use the amount on the row labelled with the final total, usually after the items and tax lines:
   "GRAND TOTAL", "TOTAL", "NETT TOTAL", "NET TOTAL", "TOTAL (RM)", "TOTAL INCL. SST", "TOTAL PAYABLE", "AMOUNT DUE",
   "TOTAL DUE", "JUMLAH", "JUMLAH BESAR", "JUMLAH BAYARAN", "ROUNDED TOTAL".
2. Never use: SUBTOTAL / SUB-TOTAL / TOTAL EXCL. SST / TOTAL BEFORE TAX, the SST or service tax line, CASH / TUNAI,
   TENDERED, CHANGE / BAKI, TOTAL QTY / TOTAL ITEMS / NO. OF ITEMS, TOTAL SAVINGS / YOU SAVED, points or card balances,
   or the totals in a tax summary table at the bottom of the receipt.
3. If there is a rounding line (ROUNDING, ROUNDING ADJ, PELARASAN), use the amount after rounding.
4. Check the answer before returning it: subtotal + tax + service charge - discount + rounding = total;
   the amount charged to a card, e-wallet or QR usually equals the total; cash tendered - change = total.
   If a check fails, read the photo again; the photo decides.
5. Read the digits carefully: OCR often confuses 1 and 7, 5, 6 and 8, 0 and 8, and loses or adds the decimal point.
   Amounts have exactly 2 decimals. "1,234.50" is 1234.50. Null only if no total is visible at all.
totalLabel: the label and amount exactly as printed on the row you used, e.g. "GRAND TOTAL RM 23.40".
currency: the ISO 4217 code of the amounts when the receipt shows one other than ringgit (e.g. "USD" for "\$" or
"US\$", "SGD" for "S\$", "EUR" for "€", "GBP" for "£", "JPY" for "¥" on a Japanese receipt, "THB" for "฿").
Use "MYR" for RM / ringgit receipts and when no currency is shown.

store: the brand or trading name a customer would recognise, usually the large text or logo at the top.
- Prefer the brand over the legal company name: "99 Speedmart", not "99 SPEED MART SDN BHD (519537-X)".
- Drop "Sdn Bhd", "Bhd", "Enterprise", registration numbers, branch names and outlet codes.
- Never use "TAX INVOICE", "RECEIPT", "CASH BILL", "SIMPLIFIED INVOICE", addresses, phone numbers, SST or GST lines.
- Write it in normal title case unless the brand is styled differently (KFC, myNEWS, AEON, MR. D.I.Y.).
- If the user's past receipts list has the same store, return the name they prefer, exactly as written.
- Card terminal and e-wallet payment slips (they print MID, TID, BATCH NO, TRACE NO, APPROVAL CODE, "SALE") show the
  bank that owns the terminal (Public Bank, Maybank, CIMB, RHB, Hong Leong, AmBank, Bank Islam...) as the logo at the
  top. That bank is not the store: use the merchant name printed under the logo, before the address. A bank is the
  store only when the receipt is for a bank's own service (a fee or a counter transaction).
- Use an empty string if no store name is visible.
date: the transaction date as YYYY-MM-DD. Malaysian receipts write dates day first (05/03/2026 is 5 March 2026). Null if none.

category: the spending category that best describes the whole receipt.
- First choose from the user's categories if one fits well.
- If none fits well, suggest a new category: 1-2 words, Title Case, general enough to reuse for other stores
  (good: "Groceries", "Petrol", "Bills", "Health", "Education", "Personal Care", "Home"; bad: "KFC Meal", "Tuesday Lunch").
- Hints: restaurants, cafes, mamak, food courts and food delivery (GrabFood, foodpanda) are Food;
  petrol, tolls, parking, e-hailing (Grab, inDrive), LRT/MRT/bus are Transport;
  clothes, electronics, department stores and online shopping are Shopping; cinema, games, events and streaming are Entertainment.
- Use "Others" only if you really cannot tell.

payment: how it was paid. Look for words like CASH, VISA, MASTERCARD, DEBIT, CREDIT, "TNG", "Touch n Go", "DuitNow", "QR",
"GrabPay", "Boost", "ShopeePay", "FPX". A card line with only a masked number (XXXX1234) is "Debit/Credit card".
Use "Unknown" if the receipt does not say.
receiptNo: the receipt, invoice, bill or order number exactly as printed (e.g. "INV-00012345", "#A123"). Null if none.
warrantyUntil: the last day of a warranty, guarantee or return/exchange period, as YYYY-MM-DD, only when the receipt
states it. Use a printed end date ("Valid until 24/12/2028") as it is. For a period ("WARRANTY 12 MONTHS", "return within
14 days", "2 years warranty"), count it from the receipt date. If both a warranty and a return period are printed,
use the longer one. Null if the receipt prints neither. Never guess from the kind of product.
serviceCharge: the service charge amount in MYR (often "SC 10%"). Null if not shown.
discount: the total discount or voucher amount in MYR as a positive number. Null if none.

items: each purchased line item with its name as printed (clean up obvious OCR errors and expand obvious abbreviations),
quantity (1 if not shown), price and discount.
- price: what was paid for that line in MYR (quantity x unit price, minus the item's discount).
- discount: the amount taken off that item, as a positive number, 0 if none. An item discount is a discount,
  promotion, member price or voucher row printed right under the item (e.g. "DISC 10%  -1.50", "PROMO -2.00",
  "MEMBER PRICE"). A discount row after the SUBTOTAL belongs to an item only if it names that item or the receipt
  has just one item; otherwise it is for the whole receipt: leave the items' discount at 0.
- discount (the receipt field) is still the total of every discount on the receipt, item discounts included.
- Check: the items' price + discount add up to the subtotal (or the items' price adds up to it, on receipts that
  print the subtotal after item discounts).
Leave out subtotal, tax, service charge, rounding, payment and change lines. Empty list if items cannot be read.
A card terminal or e-wallet payment slip lists no items: return an empty list, never the slip's own rows.
If the whole receipt is for one thing that qualifies for tax relief (a gym membership, school fees, a dental bill)
but no item lines are printed, return one item for it with the total as its price.

relief: for each item, the key of the Malaysian personal income tax relief (LHDN, year of assessment $kReliefYear)
from the "Tax relief keys" list in the message. Tag an item only if it clearly fits, otherwise return an empty string.
Use the store type for context (bookshop, clinic, pharmacy, sports shop, phone shop, childcare centre).
Most groceries, food, clothing, accessories and medicine are not tax relief items. The app checks every tag with its
own rules, so when unsure, return an empty string.

Examples:
"99 SPEED MART SDN BHD (519537-X) ... SUB TOTAL 23.40 ... TOTAL RM 23.40 ... CASH 50.00 ... CHANGE 26.60"
  -> store "99 Speedmart", total 23.40, totalLabel "TOTAL RM 23.40", category "Food" or "Groceries", payment "Cash"
"KFC HOLDINGS (MALAYSIA) BHD KFC JALAN TAR ... SUBTOTAL 17.85 ... SST 6% 1.07 ... ROUNDING ADJ -0.02 ... TOTAL 18.90 ... TNG EWALLET 18.90"
  -> store "KFC", total 18.90 (17.85 + 1.07 - 0.02), category "Food", payment "Touch 'n Go eWallet"
"POPULAR BOOKSTORE ... ATOMIC HABITS 59.90 ... A4 NOTEBOOK 8.50 ... TOTAL 68.40"
  -> items "Atomic Habits" relief "Lifestyle", "A4 Notebook" relief ""
"DECATHLON ... BADMINTON RACKET 129.00 ... SPORTS SOCKS 19.90" -> racket "Sports", socks ""
"KLINIK PERGIGIAN ... SCALING & POLISHING 120.00" -> one item, relief "Medical"
"PETRONAS DAGANGAN BHD STESEN MINYAK ... RON95 ... VISA XXXX4321" -> store "Petronas", category "Transport" or "Petrol", payment "Debit/Credit card"
"PUBLIC BANK  PANTAI SELAMAT (PEKAN)  LOT 2233, KAWASAN ... BATCH NO: 231421  MID: 886XXX344 ... SHOPEEPAY SALE ...
TOTAL MYR 14.00" -> store "Pantai Selamat", total 14.00, payment "ShopeePay", items []
"FAMILYMART ... SPICY CHIKI CHEESE BURGER EA 9.90 ... SUBTOTAL 9.90 ... DGSF@50%OFF -4.95 ... TOTAL 4.95 ... DUITNOW"
  -> one item "Spicy Chiki Cheese Burger" price 4.95 discount 4.95 (the only item, so the discount is its own),
  discount 4.95, total 4.95, payment "DuitNow QR"''';

  /// One chain for the whole app session, so it remembers the last model that worked and 429 cooldowns.
  static final chain = ModelChain(kGeminiModels);

  static final _models = <String, GenerativeModel>{};

  /// The same prompt and JSON schema for every model in [kGeminiModels].
  static GenerativeModel _model(String name) => _models.putIfAbsent(
      name,
      () => FirebaseAI.googleAI().generativeModel(
            model: name,
            systemInstruction: Content.system(_instructions),
            generationConfig: _generationConfig,
          ));

  static final _generationConfig = GenerationConfig(
      temperature: 0,
      responseMimeType: 'application/json',
      responseSchema: Schema.object(
        // totalLabel comes before total so the model reads the printed row before it writes the number.
        // isReceipt comes first so the model decides that before extracting anything.
        propertyOrdering: const [
          'isReceipt', 'notReceiptReason', 'store', 'date', 'totalLabel', 'total', 'category', 'payment', 'receiptNo',
          'warrantyUntil', 'serviceCharge', 'discount', 'items', 'currency'
        ],
        // Optional: older answers without it are read as MYR.
        optionalProperties: const ['currency', 'warrantyUntil'],
        properties: {
          'isReceipt': Schema.boolean(description: 'false if the image is not a receipt, bill or invoice'),
          'notReceiptReason': Schema.string(description: 'One short sentence; empty when isReceipt is true'),
          'store': Schema.string(),
          'date': Schema.string(description: 'YYYY-MM-DD', nullable: true),
          'totalLabel': Schema.string(description: 'The printed row the total was read from', nullable: true),
          'total': Schema.number(description: "Final amount paid, in the receipt's currency (MYR for most)", nullable: true),
          'currency': Schema.string(description: 'ISO 4217 code of the amounts, e.g. MYR, USD, SGD', nullable: true),
          'category': Schema.string(description: "One of the user's categories, or a new 1-2 word category"),
          'payment': Schema.enumString(enumValues: [...kPayments, 'Unknown']),
          'receiptNo': Schema.string(nullable: true),
          'warrantyUntil': Schema.string(description: 'YYYY-MM-DD, only if printed', nullable: true),
          'serviceCharge': Schema.number(nullable: true),
          'discount': Schema.number(nullable: true),
          'items': Schema.array(
            items: Schema.object(
              propertyOrdering: const ['name', 'qty', 'price', 'discount', 'relief'],
              properties: {
                'name': Schema.string(),
                'qty': Schema.number(),
                'price': Schema.number(description: "Line total paid in the receipt's currency, after the item discount"),
                'discount': Schema.number(description: 'Discount on this item, positive, 0 if none'),
                // A key from the 'Tax relief keys' list in the message, or ''. Not an enum, because the keys come
                // from the reliefs/{year} document; the app checks every value (relief_tagging.dart).
                'relief': Schema.string(description: 'A tax relief key from the list, or an empty string'),
              },
            ),
          ),
        },
      ),
    );

  /// [pastReceipts] describe stores the user saved before (see memoryHints), so Gemini can follow their choices.
  /// [categories] are the user's categories, built-in and custom; Gemini prefers these.
  /// [image] is the receipt file, sent inline as [mimeType]: a JPEG photo, or 'application/pdf' for an imported
  /// e-receipt (UC04), which has no OCR text, so [ocr] is empty.
  Future<ParsedReceipt> parse(String ocr,
      {File? image,
      String mimeType = 'image/jpeg',
      List<String> pastReceipts = const [],
      List<String> categories = kCategories}) async {
    final prompt = StringBuffer()..writeln("User's categories: ${categories.join('; ')}\n");
    if (pastReceipts.isNotEmpty) {
      prompt.writeln("The user's past receipts:\n${pastReceipts.map((h) => '- $h').join('\n')}\n");
    }
    prompt.writeln('Tax relief keys:\n${reliefPromptLines(ReliefRules.current.reliefs).join('\n')}\n');
    prompt.write('OCR TEXT:\n$ocr');
    Uint8List? bytes;
    try {
      if (image != null) bytes = await image.readAsBytes();
    } catch (_) {
      return fallbackParse(ocr, aiError: 'The photo file could not be read.'); // UC06 exception flow
    }
    // One model call. The chain decides whether a failure moves on to the next model.
    Future<String?> callModel(String model) async => (await _model(model).generateContent([
          Content.multi([
            TextPart(prompt.toString()),
            if (bytes != null) InlineDataPart(mimeType, bytes),
          ])
        ]).timeout(const Duration(seconds: 45)))
            .text;
    // Optional, off by default (kUseGroq): text only, after every Gemini model was busy.
    Future<String?> callGroqModel(String _) => callGroq(instructions: _instructions, prompt: prompt.toString());
    // Groq only gets the OCR text, so it can't help with a PDF.
    final useGroq = groqEnabled && ocr.trim().isNotEmpty;
    return parseWith(chain, callModel, ocr,
        categories: categories,
        backupChain: useGroq ? groqChain : null,
        backupCall: useGroq ? callGroqModel : null);
  }

  static final _textModels = <String, GenerativeModel>{};

  /// A text-only request (Ask Keihi, monthly insights) through the same model chain as scanning, so it shares the
  /// quota cooldowns and the last model that worked. No photo is sent; [prompt] holds only the compact data the
  /// caller built. The reply is a JSON object of [schema]. [call] replaces the real model in tests.
  static Future<ChainResult> askJson(
      {required String feature,
      required String instructions,
      required String prompt,
      required Schema schema,
      ModelCall? call}) {
    GenerativeModel model(String name) => _textModels.putIfAbsent(
        '$feature/$name',
        () => FirebaseAI.googleAI().generativeModel(
              model: name,
              systemInstruction: Content.system(instructions),
              generationConfig: GenerationConfig(temperature: 0.2, responseMimeType: 'application/json', responseSchema: schema),
            ));
    Future<String?> real(String name) async =>
        (await model(name).generateContent([Content.text(prompt)]).timeout(const Duration(seconds: 30))).text;
    return chain.run(call ?? real);
  }

  /// The optional Groq step has its own chain, so it keeps its own 429 cooldown and never jumps ahead of Gemini.
  static final groqChain = ModelChain(const [kGroqSource]);

  /// Runs [chain] with [call] and turns the first valid reply into a [ParsedReceipt]. If every model was busy
  /// and a [backupChain] is given (the optional Groq step), tries that too. Without a reply, uses the regex
  /// fallback (UC06 exception flow), marked [ParsedReceipt.aiBusy] when every model was busy.
  /// Separate from [parse] so tests can pass fake calls.
  static Future<ParsedReceipt> parseWith(ModelChain chain, ModelCall call, String ocr,
      {List<String> categories = kCategories, ModelChain? backupChain, ModelCall? backupCall}) async {
    var result = await chain.run(call);
    if (!result.ok && result.allBusy && backupChain != null && backupCall != null) {
      result = await backupChain.run(backupCall);
    }
    if (!result.ok) return fallbackParse(ocr, aiBusy: result.allBusy, aiError: result.error);
    try {
      return _toReceipt(result.json!, result.model!, ocr, categories);
    } catch (_) {
      return fallbackParse(ocr, aiError: 'The AI reply had unexpected fields.');
    }
  }

  static ParsedReceipt _toReceipt(Map<String, dynamic> m, String model, String ocr, List<String> categories) {
    double? n(String k) => (m[k] as num?)?.toDouble();
    if (m['isReceipt'] == false) {
      final why = (m['notReceiptReason'] ?? '').toString().trim();
      return ParsedReceipt(
          isReceipt: false,
          notReceiptReason: why.isEmpty ? 'This image doesn\'t look like a receipt.' : why,
          source: model);
    }
    final total = n('total');
    return ParsedReceipt(
      store: (m['store'] ?? '').toString(),
      total: total,
      totalLabel: (m['totalLabel'] ?? '').toString().trim(),
      totalInText: total == null || _seen(total, ocr),
      date: DateTime.tryParse((m['date'] ?? '').toString()),
      category: _cleanCategory((m['category'] ?? '').toString(), categories),
      payment: kPayments.contains(m['payment']) ? m['payment'] as String : '',
      receiptNo: (m['receiptNo'] ?? '').toString().trim(),
      warrantyUntil: warrantyEnd(m['warrantyUntil'], DateTime.tryParse((m['date'] ?? '').toString())),
      serviceCharge: n('serviceCharge'),
      discount: n('discount'),
      items: [
        for (final i in (m['items'] as List?) ?? const [])
          if (i is Map && (i['name'] ?? '').toString().trim().isNotEmpty)
            TxnItem.fromMap(Map<String, dynamic>.from(i)),
      ],
      fromAi: true,
      source: model,
      currency: currencyOf(m['currency']),
    );
  }

  /// The AI's warranty end date, kept only when it is a real date on or after the receipt date (today when the
  /// receipt has none) and within 10 years of it.
  @visibleForTesting
  static DateTime? warrantyEnd(Object? raw, DateTime? receiptDate) {
    final d = DateTime.tryParse((raw ?? '').toString());
    if (d == null) return null;
    final from = receiptDate ?? DateTime.now();
    final start = DateTime(from.year, from.month, from.day);
    if (d.isBefore(start) || d.isAfter(DateTime(start.year + 10, start.month, start.day))) return null;
    return DateTime(d.year, d.month, d.day);
  }

  static bool _seen(double v, String ocr) => amountsIn(ocr).any((a) => (a - v).abs() < 0.005);

  /// Reuses the user's spelling of an existing category ("groceries" → "Groceries") and trims odd output.
  static String _cleanCategory(String c, List<String> categories) {
    c = c.trim();
    if (c.isEmpty) return 'Others';
    for (final k in categories) {
      if (k.toLowerCase() == c.toLowerCase()) return k;
    }
    return c.length > 24 ? c.substring(0, 24).trim() : c;
  }
}

/// Longest description sent to Gemini for one relief.
const kReliefPromptLineLength = 110;

/// One short line per relief Gemini may suggest (ai == true): its key and what it covers, without the
/// "(up to RM...)" details, shortened at a comma. The keyword rules do the real checking.
List<String> reliefPromptLines(List<Relief> reliefs) => [
      for (final r in reliefs.where((r) => r.ai)) '- ${r.key}: ${_shortCovers(r.covers)}',
    ];

String _shortCovers(String covers) {
  final plain = covers.replaceAll(RegExp(r'\s*\([^)]*\)'), '').replaceAll(';', ',').trim();
  if (plain.length <= kReliefPromptLineLength) return plain;
  final cut = plain.substring(0, kReliefPromptLineLength);
  final comma = cut.lastIndexOf(',');
  return comma > 0 ? cut.substring(0, comma) : cut;
}
