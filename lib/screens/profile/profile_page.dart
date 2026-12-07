// UC09: Profile screen: avatar with this month's budget arc, name, stats, and what Keihi has learned. The gear opens Settings.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../memory/store_groups.dart';
import '../../memory/store_memory.dart';
import '../../models/month_stats.dart';
import '../../models/txn.dart';
import '../../services/device_store.dart';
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
import '../../models/recap.dart';
import '../../utils/format.dart';
import '../../widgets/settings_row.dart';
import '../../widgets/sheet.dart';
import '../recap/recap_page.dart';
import '../../models/badges.dart';
import '../../widgets/streak_badges_card.dart';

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
                  badgesSeenKey: 'badgesSeen:${Repo.uid}',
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

  /// Where the celebrated badges are remembered: this phone only, per account.
  final String badgesSeenKey;
  final DeviceStore? badgeStore; // tests
  const ProfileView(
      {super.key,
      required this.profile,
      required this.txns,
      required this.stores,
      this.email,
      required this.onEdit,
      this.loadingTxns = false,
      this.loadingStores = false,
      this.badgesSeenKey = 'badgesSeen',
      this.badgeStore});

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
      const SizedBox(height: Space.l),
      StreakBadgesCard(
        streak: receiptStreak(txns, now),
        best: longestStreak(txns),
        badges: badgesFor(all: txns, stores: stores, monthlyBudget: budget, now: now),
        ready: !loadingTxns && !loadingStores,
        seenKey: badgesSeenKey,
        store: badgeStore,
      ),
      SettingsGroup(label: 'Insights', children: [
        SettingsRow(
          icon: Icons.auto_stories_outlined,
          title: 'Monthly recap',
          subtitle: 'A short story of a past month',
          onTap: () => pickRecapMonth(context, txns, budget: budget),
        ),
      ]),
    ]);
  }
}

/// The past months with at least 3 receipts, newest first; tapping one opens its recap. A short note when there
/// is none yet.
Future<void> pickRecapMonth(BuildContext context, List<Txn> txns, {double budget = 0}) async {
  final months = recapMonths(txns, DateTime.now());
  if (months.isEmpty) {
    showSnack(context, 'A recap needs a past month with at least $kRecapMinReceipts receipts.');
    return;
  }
  final picked = await showKeihiSheet<DateTime>(
    context,
    builder: (c) => SheetBody(
      icon: Icons.auto_stories_outlined,
      title: 'Monthly recap',
      body: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final m in months.take(12))
          ListTile(
            minTileHeight: 56,
            leading: const Icon(Icons.calendar_month_outlined),
            title: Text(monthLabel(m)),
            subtitle: Text(plural(txns.where((t) => t.date.year == m.year && t.date.month == m.month).length, 'receipt')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(c, m),
          ),
      ]),
    ),
  );
  if (picked != null && context.mounted) await openRecap(context, txns, picked, budget: budget);
}
