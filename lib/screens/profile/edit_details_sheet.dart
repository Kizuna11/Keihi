// UC09: the Edit details sheet (from Profile's avatar or name, Settings and the Ledger's budget): name, monthly budget and photo.
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/sheet.dart';
import '../../widgets/soft_field.dart';
import '../../services/app_lock.dart';

/// Opens the sheet with the saved name and budget. [focusBudget] puts the cursor in the budget field (from
/// "Budget and currency" and the Ledger's Budget tile).
Future<void> showEditDetails(BuildContext context, {bool focusBudget = false}) async {
  final p = await Repo.profile().first;
  if (!context.mounted) return;
  await showKeihiSheet<void>(context,
      builder: (c) => EditDetailsSheet(profile: p, focusBudget: focusBudget, updates: Repo.profile()));
}

/// Name and monthly budget in soft filled fields, saved exactly as the old Details card did: the name trimmed,
/// the budget as a number (empty or not a number means no budget).
class EditDetailsSheet extends StatefulWidget {
  final Map<String, dynamic> profile;
  final bool focusBudget;

  /// Saves the values; replaced in tests.
  final Future<void> Function(Map<String, dynamic>) save;

  /// The profile as it changes, so a new photo shows at once; null keeps [profile].
  final Stream<Map<String, dynamic>>? updates;
  const EditDetailsSheet(
      {super.key, required this.profile, this.focusBudget = false, this.save = Repo.saveProfile, this.updates});

  /// What Save writes for these field texts.
  static Map<String, dynamic> valuesOf(String name, String budget) =>
      {'name': name.trim(), 'monthlyBudget': double.tryParse(budget) ?? 0};

  @override
  State<EditDetailsSheet> createState() => _EditDetailsSheetState();
}

class _EditDetailsSheetState extends State<EditDetailsSheet> {
  late final _name = TextEditingController(
      text: (widget.profile['name'] ?? FirebaseAuth.instance.currentUser?.displayName ?? '') as String);
  late final _budget = TextEditingController(text: () {
    final b = ((widget.profile['monthlyBudget'] as num?) ?? 0).toDouble();
    return b > 0 ? b.toStringAsFixed(2) : '';
  }());

  @override
  void dispose() {
    _name.dispose();
    _budget.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final messenger = ScaffoldMessenger.maybeOf(context);
    confirmSheet(context);
    await widget.save(EditDetailsSheet.valuesOf(_name.text, _budget.text));
    messenger?.showSnackBar(const SnackBar(content: Text('Profile saved')));
  }

  @override
  Widget build(BuildContext context) {
    return SheetBody(
      title: 'Edit details',
      body: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Semantics(
            button: true,
            label: 'Change profile photo',
            excludeSemantics: true,
            child: StreamBuilder<Map<String, dynamic>>(
              stream: widget.updates,
              initialData: widget.profile,
              builder: (c, s) => InkWell(
              customBorder: const CircleBorder(),
              onTap: () => showPhotoMenu(context, photoOf(s.data) != null),
              child: Padding(
                padding: const EdgeInsets.all(Space.xs),
                child: Stack(children: [
                  ProfileAvatar(s.data, radius: 36),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: CircleAvatar(
                        radius: 14,
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        child: Icon(Icons.camera_alt, size: 14, color: Theme.of(context).colorScheme.onPrimary)),
                  ),
                ]),
              ),
            ),
            ),
          ),
        ),
        const SizedBox(height: Space.m),
        TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: softFieldDecoration(context, label: 'Name', prefixIcon: const Icon(Icons.person_outline))),
        const SizedBox(height: Space.m),
        TextField(
            controller: _budget,
            autofocus: widget.focusBudget,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: money(Theme.of(context).textTheme.bodyLarge),
            onSubmitted: (_) => _save(),
            decoration: softFieldDecoration(context,
                label: 'Monthly budget',
                helperText: 'Leave empty for no budget',
                prefixIcon: const RmPrefix(),
                prefixIconConstraints: RmPrefix.constraints)),
      ]),
      actions: [
        FilledButton(onPressed: _save, child: const Text('Save')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      ],
    );
  }
}

/// Take a photo, choose one, or remove it. Same sizes and limits as before.
void showPhotoMenu(BuildContext context, bool hasPhoto) => showKeihiSheet<void>(
      context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(c);
                _pickPhoto(context, ImageSource.camera);
              }),
          ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(c);
                _pickPhoto(context, ImageSource.gallery);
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

Future<void> _pickPhoto(BuildContext context, ImageSource src) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  // Small enough to keep the Firestore profile document well under its 1 MiB limit.
  final x = await AppLock.instance
      .outside(() => ImagePicker().pickImage(source: src, maxWidth: 256, maxHeight: 256, imageQuality: 70));
  if (x == null) return;
  final bytes = await x.readAsBytes();
  if (bytes.length > 300 * 1024) {
    messenger?.showSnackBar(const SnackBar(content: Text('That photo is too large. Try another one.')));
    return;
  }
  await Repo.saveProfile({'photo': base64Encode(bytes)});
}
