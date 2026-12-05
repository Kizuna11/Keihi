// The logged-in app: bottom navigation between Ledger, Scan and Profile.
import 'package:flutter/material.dart';
import 'ledger/ledger_page.dart';
import 'profile/profile_page.dart';
import 'scan/scan_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _i, children: [
          LedgerPage(onScan: () => setState(() => _i = 1), onProfile: () => setState(() => _i = 2)),
          const ScanPage(),
          const ProfilePage(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _i,
          onDestinationSelected: (i) => setState(() => _i = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.receipt_long), label: 'Ledger'),
            NavigationDestination(icon: Icon(Icons.document_scanner), label: 'Scan'),
            NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
          ],
        ),
      );
}
