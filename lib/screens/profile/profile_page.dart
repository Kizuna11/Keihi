// UC09: Profile screen: name, budget, photo, categories, appearance and account actions.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/floating_nav.dart';
import '../../widgets/system_bars.dart';
import 'edit_details_sheet.dart';
import 'profile_sections.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Future<void> _deleteAccount() async {
    final ok = await confirmDialog(context,
        title: 'Delete account?',
        body: 'This permanently deletes your account and all saved transactions.',
        confirmLabel: 'Delete',
        destructive: true);
    if (!ok) return;
    try {
      await Repo.deleteAccount();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      showSnack(context,
          e.code == 'requires-recent-login'
              ? 'Please log out and log in again, then retry.'
              : e.message ?? 'Delete failed');
    }
  }

  @override
  Widget build(BuildContext context) => SystemBars(
          child: Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: StreamBuilder<Map<String, dynamic>>(
          stream: Repo.profile(),
          builder: (c, s) {
            final p = s.data ?? {};
            // Bottom: room for the floating navigation (navBottomInset).
            return ListView(
                padding: EdgeInsets.only(top: Space.m, bottom: navBottomInset(context)),
                children: [
              PhotoHeader(profile: p, onTap: () => showEditDetails(context)),
              const SizedBox(height: Space.l),
              const StatsSection(),
              const SizedBox(height: Space.m),
              const ProfileQuickTiles(),
              const SizedBox(height: Space.s),
              CategoriesSection(profile: p),
              // Debug builds only: the AI model names and their thumbs counts are for testing and the report. The
              // thumbs themselves are given on the scan review screen and saved with each receipt (aiFeedback).
              if (kDebugMode) const AiFeedbackSection(),
              AppearanceSection(profile: p),
              AccountSection(onDeleteAccount: _deleteAccount),
            ]);
          },
        ),
      ));
}
