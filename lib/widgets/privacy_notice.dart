// Privacy notice: what happens to a receipt photo and its details (shown before the first scan and from Profile).
import 'package:flutter/material.dart';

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
  'You can delete your account and all its data at any time: Profile > Delete account.',
];

/// Shows the notice. With [askToContinue], it has Cancel and Continue and returns true only for Continue;
/// otherwise it has one Close button (and returns true).
Future<bool> showPrivacyNotice(BuildContext context, {bool askToContinue = false}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.privacy_tip_outlined),
      title: const Text('Your receipts and privacy'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final p in kPrivacyPoints)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('•  '),
                Expanded(child: Text(p)),
              ]),
            ),
        ]),
      ),
      actions: askToContinue
          ? [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Continue')),
            ]
          : [TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Close'))],
    ),
  );
  return ok ?? false;
}
