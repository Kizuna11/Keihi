// The logged-in app: bottom navigation between Ledger, Scan and Profile.
import 'package:flutter/material.dart';
import '../models/relief.dart';
import '../services/repo.dart';
import 'ledger/ledger_page.dart';
import 'profile/profile_page.dart';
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
