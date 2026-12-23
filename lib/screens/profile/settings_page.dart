// UC09: Settings (from Profile's gear): light / dark, Personalization, Data and privacy, AI and scanning, and Account.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import '../../memory/store_groups.dart';
import '../../memory/store_memory.dart';
import '../../models/budgets.dart';
import '../../models/txn.dart';
import '../../services/ai_feedback.dart';
import '../../services/gemini_service.dart' show kGeminiModels;
import '../../services/repo.dart';
import '../../theme/appearance.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/large_title.dart';
import '../../widgets/motion.dart';
import '../../widgets/profile_stats.dart';
import '../../widgets/settings_group.dart';
import '../../widgets/settings_row.dart';
import '../../widgets/sheet.dart';
import '../../widgets/sun_moon_toggle.dart';
import '../ask/ask_keihi_page.dart';
import '../auth/change_password_page.dart';
import '../ledger/relief_page.dart';
import '../ledger/year_summary_page.dart';
import '../onboarding/intro_page.dart';
import '../testing/help_improve_group.dart';
import 'app_lock_row.dart';
import 'appearance_page.dart';
import 'budgets_page.dart';
import 'learned_stores_page.dart';
import 'privacy_page.dart';
import 'profile_sections.dart';

/// Reads the signed-in user's profile, transactions and learned stores, and shows [SettingsView].
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, dynamic>>(
        stream: Repo.profile(),
        builder: (c, p) => StreamBuilder<List<Txn>>(
          stream: Repo.txns(),
          builder: (c, t) => StreamBuilder<List<StoreMemory>>(
            stream: Repo.storeMemoriesStream(),
            builder: (c, m) => SettingsView(
              profile: p.data ?? const {},
              txns: t.data ?? const [],
              // Duplicates of one store count once (see store_groups.dart).
              storeCount: groupStores(m.data ?? const []).length,
              email: FirebaseAuth.instance.currentUser?.email,
              uid: FirebaseAuth.instance.currentUser?.uid,
            ),
          ),
        ),
      );
}

/// The Settings screen for this data. Each row says where it goes and shows its current value. There is no
/// Language row: Keihi has no translations. The app lock is a switch under Data and privacy.
class SettingsView extends StatelessWidget {
  final Map<String, dynamic> profile;
  final List<Txn> txns;
  final int storeCount;
  final String? email; // the signed-in account, under Log out
  final String? uid; // the signed-in account, for the researcher-only results row

  /// Shows the AI model row; on in debug builds only.
  final bool debug;
  const SettingsView(
      {super.key, required this.profile, required this.txns, required this.storeCount, this.email, this.uid, this.debug = kDebugMode});

  @override
  Widget build(BuildContext context) {
    final look = AppearanceSettings.fromProfile(profile);
    final budget = ((profile['monthlyBudget'] as num?) ?? 0).toDouble();
    final now = DateTime.now();
    final reliefItems = ProfileStats.of(txns, now).reliefItemsThisYear;
    final feedback = countFeedback(txns);
    final rated = feedback.values.fold(0, (n, f) => n + f.good + f.bad);
    final correct = feedback.values.fold(0, (n, f) => n + f.good);
    var i = 0; // stagger index: the first rows come in one after another
    Widget row(Widget w) => Stagger(index: i++, child: w);

    return StaggerScope(
      child: LargeTitlePage(title: 'Settings', subtitle: 'Make Keihi feel like yours.', children: [
        SettingsGroup(children: [
          row(ThemeModeRow(
            dark: Theme.of(context).brightness == Brightness.dark,
            onChanged: (dark) => Repo.saveProfile({'themeMode': dark ? 'dark' : 'light'}),
          )),
        ]),
        SettingsGroup(label: 'Personalization', children: [
          row(SettingsRow(
            icon: Icons.palette_outlined,
            title: 'Appearance',
            subtitle: look.summary,
            onTap: () => openPage(context, const AppearancePage()),
          )),
          row(SettingsRow(
            icon: Icons.account_balance_wallet_outlined,
            title: 'Budget and currency',
            subtitle: [
              budget > 0 ? '${formatMoney(budget)} a month' : 'No monthly budget',
              if (categoryBudgetsOf(profile).isNotEmpty) plural(categoryBudgetsOf(profile).length, 'category budget'),
              'Ringgit (RM)',
            ].join(' · '),
            onTap: () => openPage(context, const BudgetsPage()),
          )),
          row(SettingsRow(
            icon: Icons.category_outlined,
            title: 'Categories',
            subtitle: _countOf(Repo.categoriesOf(profile).length),
            onTap: () => _showCategories(context),
          )),
        ]),
        // No Alerts section: reminders are set where they belong (a receipt's warranty, Budgets).
        SettingsGroup(label: 'Data and privacy', children: [
          row(SettingsRow(
            icon: Icons.history,
            title: 'Learned stores',
            subtitle: storeCount == 0 ? 'Nothing learned yet' : '${plural(storeCount, 'store')} remembered',
            onTap: () => openPage(context, const LearnedStoresPage()),
          )),
          row(SettingsRow(
            icon: Icons.account_balance_rounded,
            title: 'Tax relief',
            subtitle: '${plural(reliefItems, 'item')} tagged in ${now.year}',
            onTap: () => openPage(context, ReliefPage(year: now.year)),
          )),
          // The same Year summary as Tax relief > Year summary, with its Export PDF button.
          row(SettingsRow(
            icon: Icons.ios_share_outlined,
            title: 'Export tax relief PDF',
            subtitle: 'Your ${now.year} tax relief summary, to share or save',
            onTap: () => openPage(context, YearSummaryPage(year: now.year)),
          )),
          row(SettingsRow(
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy',
            subtitle: 'What happens to your receipt photos and details',
            onTap: () => openPage(context, const PrivacyPage()),
          )),
          row(const AppLockRow()),
          row(SettingsRow(
            icon: Icons.waving_hand_outlined,
            title: 'Show intro again',
            subtitle: 'The three-page tour of Keihi',
            onTap: () => showIntro(context),
          )),
        ]),
        SettingsGroup(label: 'AI and scanning', children: [
          row(SettingsRow(
            icon: Icons.auto_awesome_outlined,
            title: 'Ask Keihi',
            subtitle: 'Questions about your spending',
            onTap: () => openPage(context, const AskKeihiPage()),
          )),
          row(SettingsRow(
            icon: Icons.thumbs_up_down_outlined,
            title: 'Scan feedback',
            subtitle: rated == 0 ? 'Rate a result on the review screen' : '$rated rated · $correct correct',
            onTap: () => _showFeedback(context, feedback, rated, correct),
          )),
          // Debug builds only: which AI model reads receipts first, for testing and the report.
          if (debug)
            row(SettingsRow(
              icon: Icons.auto_awesome_outlined,
              title: 'AI model',
              subtitle: kGeminiModels.first,
              onTap: () => _showModels(context),
            )),
        ]),
        // User testing (feature_flags.dart); nothing shows when it is off.
        HelpImproveGroup(uid: uid),
        SettingsGroup(label: 'Account', children: [
          row(SettingsRow(
            icon: Icons.password,
            title: 'Change password',
            subtitle: 'The password you log in with',
            onTap: () => openPage(context, const ChangePasswordPage()),
          )),
          // Same as before: logs out straight away.
          row(SettingsRow(
            icon: Icons.logout,
            title: 'Log out',
            subtitle: email,
            onTap: () => FirebaseAuth.instance.signOut(),
          )),
          row(SettingsRow(
            icon: Icons.delete_forever,
            title: 'Delete account',
            subtitle: 'Your account and all saved transactions',
            destructive: true,
            onTap: () => confirmDeleteAccount(context),
          )),
        ]),
      ]),
    );
  }

  static String _countOf(int n) => n == 1 ? '1 category' : '$n categories';

  void _showCategories(BuildContext context) => showKeihiSheet<void>(
        context,
        builder: (c) => StreamBuilder<Map<String, dynamic>>(
          stream: Repo.profile(),
          initialData: profile,
          builder: (c, s) => SheetBody(
            title: 'Categories',
            body: CategoryChips(profile: s.data ?? const {}),
            actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Done'))],
          ),
        ),
      );

  void _showFeedback(BuildContext context, Map<String, FeedbackCount> counts, int rated, int correct) =>
      showKeihiSheet<void>(
        context,
        builder: (c) => SheetBody(
          icon: Icons.thumbs_up_down_outlined,
          title: 'Scan feedback',
          body: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(rated == 0
                ? 'No feedback yet. Answer "Is this result correct?" when you review a scan.'
                : 'You rated $rated scan results: $correct correct and ${rated - correct} not correct. '
                    'Your answers are saved with each receipt.'),
            if (debug && counts.isNotEmpty) ...[const SizedBox(height: Space.m), AiFeedbackList(counts)],
          ]),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))],
        ),
      );

  void _showModels(BuildContext context) => showKeihiSheet<void>(
        context,
        builder: (c) => SheetBody(
          icon: Icons.auto_awesome_outlined,
          title: 'AI model',
          body: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Tried in this order (debug builds only):'),
            const SizedBox(height: Space.s),
            for (final (i, m) in kGeminiModels.indexed) Text('${i + 1}. $m'),
          ]),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))],
        ),
      );
}

/// Delete account, with the same confirmation and messages as before.
Future<void> confirmDeleteAccount(BuildContext context) async {
  final ok = await confirmDialog(context,
      title: 'Delete account?',
      body: 'This permanently deletes your account and all saved transactions.',
      confirmLabel: 'Delete',
      destructive: true);
  if (!ok) return;
  try {
    await Repo.deleteAccount();
  } on FirebaseAuthException catch (e) {
    if (!context.mounted) return;
    showSnack(context,
        e.code == 'requires-recent-login' ? 'Please log out and log in again, then retry.' : e.message ?? 'Delete failed');
  }
}
