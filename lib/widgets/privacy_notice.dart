// Privacy notice: what happens to a receipt photo and its details (shown before the first scan; the Privacy screen in Settings shows the same points).
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import 'sheet.dart';

/// Each point of the notice, in short plain sentences, in the order of the Privacy screen (kPrivacyGroups).
const kPrivacyPoints = [
  // When you scan
  "We send your receipt photo to Google's AI (Gemini) so it can read the store, total, items and how you paid. "
      'The words Keihi reads from the photo go with it, and so does a short list of stores you saved before, so it '
      'files them the way you like. An imported PDF is sent the same way.',
  // When you scan: another currency
  'For foreign receipts, Keihi asks a public exchange-rate service for the rate. Only the currency and the date are '
      'sent.',
  // Stays on your phone
  'A small copy of your receipt photo or PDF is saved on this phone only, as proof for tax relief. It is never '
      'uploaded. It is deleted when you delete the receipt or uninstall Keihi.',
  // Saved online
  'The details you save (store, total, date, category, how you paid, items) are kept in your Keihi account. Only '
      "you can see them. Your account is stored on Google's servers.",
  // We don't keep
  "We don't save the full receipt text. Staff names, member numbers and card digits are not kept.",
  // When you ask Keihi
  'When you use Ask Keihi or monthly insights, a short list of your spending (date, store, category, amount, tax '
      "tag) is sent to Google's AI so it can answer. It also has the names of items tagged for tax relief. No photos. "
      'No email.',
  // Your choice
  'You can delete your account and everything saved in it at any time. Go to Settings, then Delete account.',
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
