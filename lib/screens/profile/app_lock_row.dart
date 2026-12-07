// Settings > Data and privacy: the "Require fingerprint or face to open Keihi" switch (device only, off by default).
import 'package:flutter/material.dart';
import '../../services/app_lock.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/mascot.dart';
import '../../widgets/sheet.dart';

class AppLockRow extends StatefulWidget {
  final AppLock? lock; // tests
  const AppLockRow({super.key, this.lock});

  @override
  State<AppLockRow> createState() => _AppLockRowState();
}

class _AppLockRowState extends State<AppLockRow> {
  AppLock get _lock => widget.lock ?? AppLock.instance;
  bool _working = false;

  Future<void> _set(bool on) async {
    if (_working) return;
    if (!on) {
      await _lock.turnOff();
      if (mounted) showSnack(context, 'App lock is off');
      return;
    }
    setState(() => _working = true);
    final r = await _lock.turnOn();
    if (!mounted) return;
    setState(() => _working = false);
    switch (r) {
      case LockResult.ok:
        showSnack(context, 'App lock is on. Keihi locks 30 seconds after you leave it.');
      case LockResult.noBiometrics:
        await _explainNoBiometrics();
      default:
        showSnack(context, 'App lock is still off');
    }
  }

  Future<void> _explainNoBiometrics() => showKeihiSheet<void>(
        context,
        builder: (c) => SheetBody(
          leading: const Mascot(size: 72, expression: MascotExpression.hiding),
          title: 'No fingerprint or face on this phone',
          body: const Text('To use the app lock, first add a fingerprint or face in your phone settings '
              '(usually Security or Biometrics). Then turn this on. Your phone PIN works too if a scan fails.\n\n'
              'The app lock stays off for now.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<bool>(
      valueListenable: _lock.enabled,
      builder: (c, on, _) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        minTileHeight: 56,
        secondary: DecoratedBox(
          decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: Radii.small),
          child: SizedBox.square(dimension: 40, child: Icon(Icons.fingerprint, size: 22, color: cs.onSecondaryContainer)),
        ),
        title: const Text('App lock', style: TextStyle(fontWeight: FontWeight.w600)),
        subtitle: const Text('Require fingerprint or face to open Keihi. On this phone only.'),
        value: on,
        onChanged: _working ? null : _set,
      ),
    );
  }
}
