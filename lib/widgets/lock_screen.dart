// The app lock screen: covers Keihi (which keeps running underneath) until fingerprint, face or the phone PIN unlocks it.
import 'package:flutter/material.dart';
import '../services/app_lock.dart';
import '../theme/keihi_theme.dart';
import 'mascot.dart';

/// Puts the lock screen over [child] while [lock] is locked. Goes inside MaterialApp.builder, so it has the theme.
class AppLockGate extends StatelessWidget {
  final Widget child;
  final AppLock? lock; // tests
  const AppLockGate({super.key, required this.child, this.lock});

  @override
  Widget build(BuildContext context) {
    final l = lock ?? AppLock.instance;
    return ValueListenableBuilder<bool>(
      valueListenable: l.locked,
      builder: (c, locked, _) => Stack(fit: StackFit.expand, children: [
        // Hidden from screen readers and touch while locked, but kept alive: nothing under it is lost.
        ExcludeSemantics(excluding: locked, child: AbsorbPointer(absorbing: locked, child: child)),
        if (locked) LockScreen(lock: l),
      ]),
    );
  }
}

class LockScreen extends StatefulWidget {
  final AppLock lock;
  const LockScreen({super.key, required this.lock});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String? _message;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    // Asks straight away; the button is there after a cancel or a failed try.
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    if (_asking || !mounted) return;
    setState(() => _asking = true);
    final r = await widget.lock.unlock();
    if (!mounted) return;
    setState(() {
      _asking = false;
      _message = r == LockResult.noBiometrics
          ? 'This phone has no fingerprint, face or PIN any more, so the app lock was turned off.'
          : lockMessage(r);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Material(
      color: cs.surface,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.l),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Mascot(size: 112, expression: MascotExpression.hiding),
              const SizedBox(height: Space.l),
              Semantics(header: true, child: Text('Keihi is locked', textAlign: TextAlign.center, style: tt.headlineSmall)),
              const SizedBox(height: Space.s),
              Text('Use your fingerprint, face or phone PIN to open it.',
                  textAlign: TextAlign.center, style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
              if (_message case final m?) ...[
                const SizedBox(height: Space.m),
                Semantics(
                  liveRegion: true,
                  child: Text(m, textAlign: TextAlign.center, style: tt.bodyMedium?.copyWith(color: cs.error)),
                ),
              ],
              const SizedBox(height: Space.l),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
                onPressed: _asking ? null : _unlock,
                icon: const Icon(Icons.fingerprint),
                label: const Text('Unlock'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
