// The logged-in app: bottom navigation between Ledger, Scan and Profile.
import 'package:flutter/material.dart';
import '../models/relief.dart';
import '../services/repo.dart';
import '../services/shortcuts.dart';
import '../widgets/dialogs.dart';
import 'ledger/ledger_page.dart';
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
    // Home-screen shortcuts: one picked before login (or before this screen existed) is handled now.
    pendingShortcut.addListener(_openShortcut);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openShortcut());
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
        openPage(context, const ReviewPage.manual());
    }
  }

  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _tabIndex, children: [
          LedgerPage(onScan: () => setState(() => _tabIndex = 1), onProfile: () => setState(() => _tabIndex = 2)),
          const ScanPage(),
          const ProfilePage(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tabIndex,
          onDestinationSelected: (i) => setState(() => _tabIndex = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.receipt_long), label: 'Ledger'),
            NavigationDestination(icon: Icon(Icons.document_scanner), label: 'Scan'),
            NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
          ],
        ),
      );
}
