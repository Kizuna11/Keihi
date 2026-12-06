// UC09: Profile screen: name, budget, photo, categories, appearance and account actions.
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/floating_nav.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/sheet.dart';
import '../../widgets/system_bars.dart';
import 'profile_sections.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _name = TextEditingController(), _budget = TextEditingController();

  @override
  void initState() {
    super.initState();
    Repo.profile().first.then((p) {
      if (!mounted) return;
      setState(() {
        _name.text = (p['name'] ?? FirebaseAuth.instance.currentUser?.displayName ?? '') as String;
        final b = ((p['monthlyBudget'] as num?) ?? 0).toDouble();
        _budget.text = b > 0 ? b.toStringAsFixed(2) : '';
      });
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    await Repo.saveProfile({'name': _name.text.trim(), 'monthlyBudget': double.tryParse(_budget.text) ?? 0});
    if (mounted) showSnack(context, 'Profile saved');
  }

  Future<void> _pickPhoto(ImageSource src) async {
    // Small enough to keep the Firestore profile document well under its 1 MiB limit.
    final x = await ImagePicker().pickImage(source: src, maxWidth: 256, maxHeight: 256, imageQuality: 70);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    if (bytes.length > 300 * 1024) {
      if (mounted) showSnack(context, 'That photo is too large. Try another one.');
      return;
    }
    await Repo.saveProfile({'photo': base64Encode(bytes)});
  }

  void _photoMenu(bool hasPhoto) => showKeihiSheet<void>(
        context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('Take a photo'),
                onTap: () {
                  Navigator.pop(c);
                  _pickPhoto(ImageSource.camera);
                }),
            ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Choose from gallery'),
                onTap: () {
                  Navigator.pop(c);
                  _pickPhoto(ImageSource.gallery);
                }),
            if (hasPhoto)
              ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Remove photo'),
                  onTap: () {
                    Navigator.pop(c);
                    Repo.saveProfile({'photo': ''});
                  }),
          ]),
        ),
      );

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
              PhotoHeader(profile: p, onTap: () => _photoMenu(photoOf(p) != null)),
              const SizedBox(height: Space.l),
              const StatsSection(),
              const SizedBox(height: Space.m),
              const ProfileQuickTiles(),
              const SizedBox(height: Space.s),
              DetailsSection(name: _name, budget: _budget, onSave: _save),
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
