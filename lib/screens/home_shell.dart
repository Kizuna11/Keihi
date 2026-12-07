// The logged-in app: floating navigation between Ledger, Scan and Profile.
import 'package:flutter/material.dart';
import '../models/relief.dart';
import '../services/reminders.dart';
import '../services/repo.dart';
import '../services/shortcuts.dart';
import '../widgets/floating_nav.dart';
import '../widgets/sheet.dart';
import 'ledger/ledger_page.dart';
import 'onboarding/intro_page.dart';
import 'profile/profile_page.dart';
import 'scan/review_page.dart';
import 'scan/scan_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  @override
  void initState() {
    super.initState();
    // Signed in now, so the read-only relief rules can be read. Not awaited: the built-in list is used until
    // they arrive, and if they can't be read.
    Repo.loadReliefs(kReliefYear);
    // Privacy: older versions saved each receipt's OCR text; remove it once. Not awaited.
    Repo.clearOldReceiptText();
    // Warranty reminders: this account's only (another account's are removed). Not awaited.
    Repo.txns().first.then(Reminders.instance.syncWarranties, onError: (_) {});
    // Home-screen shortcuts: one picked before login (or before this screen existed) is handled now.
    pendingShortcut.addListener(_openShortcut);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openShortcut());
    // First-run intro, once per account (profile `onboardingDone`). If the profile can't be read, it is skipped.
    Repo.profile().first.then((p) {
      if (mounted && !onboardingDone(p)) showIntro(context);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    pendingShortcut.removeListener(_openShortcut);
    super.dispose();
  }

  /// Opens the screen for the shortcut the user picked: the Scan tab, or the Add expense form.
  void _openShortcut() {
    final shortcut = pendingShortcut.value;
    if (shortcut == null || !mounted) return;
    pendingShortcut.value = null;
    switch (shortcut) {
      case AppShortcut.scanReceipt:
        Navigator.of(context).popUntil((r) => r.isFirst);
        setState(() => _tabIndex = 1);
      case AppShortcut.addExpense:
        setState(() => _tabIndex = 0);
        showKeihiSheet<void>(context, tall: true, builder: (_) => const ReviewPage.manual());
    }
  }

  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        // The pages scroll behind the floating navigation; it sets their bottom padding (MediaQuery.padding).
        extendBody: true,
        body: IndexedStack(index: _tabIndex, children: [
          LedgerPage(onScan: () => setState(() => _tabIndex = 1), onProfile: () => setState(() => _tabIndex = 2)),
          const ScanPage(),
          ProfilePage(onBack: () => setState(() => _tabIndex = 0)),
        ]),
        bottomNavigationBar: FloatingNav(
          selectedIndex: _tabIndex,
          onSelected: (i) => setState(() => _tabIndex = i),
        ),
      );
}
