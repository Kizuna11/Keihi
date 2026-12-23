// The gentle "How was scanning?" sheet after a tester's 3rd saved scan (at most once in 14 days, never after they
// have sent anything); a face sends a quick feedback response about Scanning.
import 'package:flutter/material.dart';
import '../../models/user_testing_text.dart';
import '../../services/user_testing.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/sheet.dart';
import 'quick_feedback_page.dart';
import 'testing_widgets.dart';

/// Called by the review page after a new scanned receipt is saved, with its navigator (the page is closing). Never
/// throws and never holds up the save.
void afterScanSaved(NavigatorState nav, {Duration wait = const Duration(milliseconds: 1200)}) {
  UserTesting.instance.noteScanSaved().then((show) async {
    if (!show) return;
    await Future<void>.delayed(wait); // after the coin and the "Saved" message
    final context = nav.mounted ? nav.overlay?.context : null;
    if (context != null && context.mounted) await showScanPrompt(context);
  }).catchError((Object _) {});
}

/// The sheet itself: five faces and Maybe later.
Future<void> showScanPrompt(BuildContext context) async {
  final rating = await showKeihiSheet<int>(context, builder: (c) => const _ScanPrompt());
  if (rating == null) return;
  final o = await UserTesting.instance.submit('quick', quickAnswers(rating, 'scanning', '', source: 'scanPrompt'));
  if (context.mounted) showSnack(context, '${UtText.thanksTitle} ${sendMessage(o)}');
}

class _ScanPrompt extends StatelessWidget {
  const _ScanPrompt();

  @override
  Widget build(BuildContext context) => SheetBody(
        title: UtText.scanPromptTitle,
        body: Padding(
          padding: const EdgeInsets.only(top: Space.s),
          child: FaceRow(value: null, labels: UtText.quickFaces, onPick: (v) => confirmSheet(context, v)),
        ),
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: () => Navigator.pop(context),
            child: const Text(UtText.maybeLater),
          ),
        ],
      );
}
