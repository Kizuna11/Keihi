// Privacy notice: what happens to a receipt photo and its details (shown before the first scan; the Privacy screen in Settings shows the same points).
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import 'sheet.dart';

/// Each point of the notice, in plain words.
const kPrivacyPoints = [
  'Your receipt photo and the text read from it are sent to Google\'s Gemini AI (through Firebase) to read the '
      'store, total, items and payment method.',
  "When you save, a smaller copy of the photo (or the PDF you imported) is kept only on this phone, in Keihi's "
      'private folder, as proof for tax relief claims. It is not uploaded. It is deleted with the transaction, and when Keihi is uninstalled.',
  'What you save (store, total, date, category, payment method and items) is kept in your account in Google '
      'Firebase. Only you can see it.',
  'The full text of the receipt is not saved, so staff names, member numbers and card digits printed on it '
      'are not kept.',
  'You can delete your account and all its data at any time: Settings > Delete account.',
  'A short summary of your receipts (dates, stores, categories, amounts and tax tags; no photos and no email) is sent '
      "to Google's AI only when you use Ask Keihi or monthly insights.",
];

/// Shows the notice. With [askToContinue], it has Cancel and Continue and returns true only for Continue;
/// otherwise it has one Close button (and returns true).
Future<bool> showPrivacyNotice(BuildContext context, {bool askToContinue = false}) async {
  final ok = await showKeihiSheet<bool>(
    context,
    builder: (c) => SheetBody(
      icon: Icons.privacy_tip_outlined,
      title: 'Your receipts and privacy',
      body: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final p in kPrivacyPoints)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('•  '),
              Expanded(child: Text(p)),
            ]),
          ),
      ]),
      actions: askToContinue
          ? [
              FilledButton(onPressed: () => confirmSheet(c, true), child: const Text('Continue')),
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            ]
          : [FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Close'))],
    ),
  );
  return ok ?? false;
}
