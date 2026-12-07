// UC09: Profile screen: avatar with this month's budget arc, name, stats, and what Keihi has learned. The gear opens Settings.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../memory/store_groups.dart';
import '../../memory/store_memory.dart';
import '../../models/month_stats.dart';
import '../../models/txn.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/floating_nav.dart';
import '../../widgets/learned_chips.dart';
import '../../widgets/mascot.dart';
import '../../widgets/motion.dart';
import '../../widgets/profile_stats.dart';
import '../../widgets/settings_group.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/system_bars.dart';
import 'edit_details_sheet.dart';
import 'learned_stores_page.dart';
import 'profile_sections.dart';
import 'settings_page.dart';
import 'store_sheet.dart';

/// The Profile tab. Everything comes from the signed-in user's own profile, transactions and learned stores.
/// It is a root tab, so it has no back arrow; the phone's back button returns to the Ledger (HomeShell).
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // One subscription each for the page's life.
  final _profile = Repo.profile();
  final _txns = Repo.txns();
  final _stores = Repo.storeMemoriesStream();

  @override
  Widget build(BuildContext context) => SystemBars(
        child: Scaffold(
          appBar: AppBar(
            centerTitle: true,
            automaticallyImplyLeading: false,
            title: const Text('Profile'),
            actions: [
              IconButton(
                  tooltip: 'Settings',
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => openPage(context, const SettingsPage())),
            ],
          ),
          body: StreamBuilder<Map<String, dynamic>>(
            stream: _profile,
            builder: (c, p) => StreamBuilder<List<Txn>>(
              stream: _txns,
              builder: (c, t) => StreamBuilder<List<StoreMemory>>(
                stream: _stores,
                builder: (c, m) => ProfileView(
                  profile: p.data ?? const {},
                  txns: t.data ?? const [],
                  stores: m.data ?? const [],
                  loadingTxns: !t.hasData && !t.hasError,
                  loadingStores: !m.hasData && !m.hasError,
                  email: FirebaseAuth.instance.currentUser?.email,
                  onEdit: () => showEditDetails(context),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The Profile tab's content for this data: header, stats and what Keihi has learned.
class ProfileView extends StatelessWidget {
  final Map<String, dynamic> profile;
  final List<Txn> txns;
  final List<StoreMemory> stores;
  final String? email;
  final VoidCallback onEdit;

  /// While the first transactions or learned stores load, their sections shimmer instead of showing zeros.
  final bool loadingTxns, loadingStores;
  const ProfileView(
      {super.key,
      required this.profile,
      required this.txns,
      required this.stores,
      this.email,
      required this.onEdit,
      this.loadingTxns = false,
      this.loadingStores = false});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final month = MonthStats(txns, monthOf(now), now);
    final budget = ((profile['monthlyBudget'] as num?) ?? 0).toDouble();
    final cs = Theme.of(context).colorScheme;
    // Top: room so the avatar and its arc sit clear of the app bar. Bottom: room for the floating navigation.
    return ListView(padding: EdgeInsets.only(top: Space.l, bottom: navBottomInset(context)), children: [
      ProfileHeader(profile: profile, email: email, spent: month.total, budget: budget, onEdit: onEdit),
      const SizedBox(height: Space.m),
      FadeSwitcher(
          child: loadingTxns
              ? const TilesSkeleton(key: ValueKey('loading'))
              : KeyedSubtree(key: const ValueKey('stats'), child: ProfileStatsRow(ProfileStats.of(txns, now)))),
      const SizedBox(height: Space.l),
      SettingsGroup(
        label: 'What Keihi has learned',
        trailing: TextButton(onPressed: () => openPage(context, const LearnedStoresPage()), child: const Text('Manage')),
        padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, 0),
        children: [
          if (loadingStores)
            const Padding(padding: EdgeInsets.only(bottom: Space.m), child: LinesSkeleton())
          else
          LearnedChips(
            LearnedSummary.of(stores, txns, now),
            onStore: (g) => showStoreSheet(context,
                group: g, all: groupStores(stores), txns: txns, categories: Repo.categoriesOf(profile)),
            empty: Padding(
              padding: const EdgeInsets.only(bottom: Space.m),
              child: Row(children: [
                const Mascot(size: 56, expression: MascotExpression.sleepy),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Text(
                    'Nothing learned yet. Save a receipt and Keihi starts remembering your stores, categories '
                    'and tax relief.',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    ]);
  }
}
