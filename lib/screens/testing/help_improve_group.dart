// Settings > Help improve Keihi: Share feedback (first, highlighted) and the short test; Expert review only with
// kEvaluatorMode, the results only for the researcher's account. Hidden when kUserTestingEnabled is false.
import 'package:flutter/material.dart';
import '../../config/feature_flags.dart';
import '../../models/user_testing_text.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/settings_group.dart';
import '../../widgets/settings_row.dart';
import 'expert_review_page.dart';
import 'quick_feedback_page.dart';
import 'results_page.dart';
import 'tester_setup.dart';

class HelpImproveGroup extends StatelessWidget {
  final bool enabled;

  /// The signed-in account; the results row shows only when it is [researcherUid].
  final String? uid;
  final String researcherUid;

  /// Shows Expert review (for evaluators).
  final bool evaluatorMode;
  const HelpImproveGroup(
      {super.key,
      this.enabled = kUserTestingEnabled,
      this.uid,
      this.researcherUid = kResearcherUid,
      this.evaluatorMode = kEvaluatorMode});

  @override
  Widget build(BuildContext context) {
    if (!enabled) return const SizedBox.shrink();
    return SettingsGroup(label: UtText.section, children: [
      SettingsRow(
        icon: Icons.chat_bubble_outline_rounded,
        title: UtText.quickTitle,
        subtitle: UtText.quickSubtitle,
        highlight: true,
        onTap: () => openPage(context, const QuickFeedbackPage()),
      ),
      SettingsRow(
        icon: Icons.checklist_rounded,
        title: UtText.testTitle,
        subtitle: UtText.testSubtitle,
        onTap: () => openShortTest(context),
      ),
      if (evaluatorMode)
        SettingsRow(
          icon: Icons.fact_check_outlined,
          title: UtText.expertTitle,
          subtitle: UtText.expertSubtitle,
          onTap: () => openPage(context, const ExpertReviewPage()),
        ),
      if (uid != null && uid == researcherUid)
        SettingsRow(
          icon: Icons.insights_outlined,
          title: UtText.resultsTitle,
          subtitle: UtText.resultsSubtitle,
          onTap: () => openPage(context, const ResultsPage()),
        ),
    ]);
  }
}
