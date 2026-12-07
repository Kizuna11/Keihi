// The sign-in and sign-up moment, separate from Firebase: its phases (idle, loading, success, error), its texts and the full-screen overlay.
import 'package:flutter/material.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/mascot.dart';

/// Where the login form is. Firebase Auth decides; this only says what to show.
enum SignInPhase { idle, loading, success, error }

/// The phase from the screen's flags: an error wins (the form comes back), then success, then waiting.
SignInPhase signInPhase({required bool busy, required bool done, required bool hasError}) {
  if (hasError) return SignInPhase.error;
  if (done) return SignInPhase.success;
  if (busy) return SignInPhase.loading;
  return SignInPhase.idle;
}

/// "Aina" from "Aina Binti Ahmad"; '' when there is no name.
String firstNameOf(String? name) {
  final n = (name ?? '').trim();
  return n.isEmpty ? '' : n.split(RegExp(r'\s+')).first;
}

/// A quick format check for the green tick (not validation: Firebase still decides).
bool looksLikeEmail(String s) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(s.trim());

String waitingText({required bool register}) => register ? 'Creating your account...' : 'Signing you in...';

/// "Welcome back, Aina" after signing in; "Welcome to Keihi, Aina!" after creating an account. Without a name, the
/// greeting alone.
String welcomeText({required bool register, String? firstName}) {
  final n = (firstName ?? '').trim();
  return register ? 'Welcome to Keihi${n.isEmpty ? '' : ', $n'}!' : 'Welcome back${n.isEmpty ? '' : ', $n'}';
}

/// The full-screen moment over the dimmed form while signing in, and the welcome once it worked. It only shows
/// what is happening: the app moves on as soon as Firebase says so, and this fades away with the login screen.
/// With reduce animations the texts change at once.
class AuthMoment extends StatelessWidget {
  final SignInPhase phase;
  final bool register;
  final String firstName;
  const AuthMoment({super.key, required this.phase, required this.register, this.firstName = ''});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final duration = reduce ? Duration.zero : Motion.medium;
    final show = phase == SignInPhase.loading || phase == SignInPhase.success;
    final success = phase == SignInPhase.success;
    final text = success ? welcomeText(register: register, firstName: firstName) : waitingText(register: register);
    return IgnorePointer(
      ignoring: !show,
      child: AnimatedOpacity(
        opacity: show ? 1 : 0,
        // Fades in a beat after the button starts shrinking, so the spinner is seen first.
        duration: reduce ? Duration.zero : const Duration(milliseconds: 350),
        curve: const Interval(0.3, 1, curve: Curves.easeOut),
        child: !show
            ? const SizedBox.expand()
            : ColoredBox(
                color: cs.surface.withValues(alpha: 0.94),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(Space.l),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Mascot(size: 112, expression: success ? MascotExpression.happy : MascotExpression.reading),
                      const SizedBox(height: Space.l),
                      Semantics(
                        liveRegion: true,
                        child: AnimatedSwitcher(
                          duration: duration,
                          transitionBuilder: (c, a) => FadeTransition(
                              opacity: a,
                              child: SlideTransition(
                                  position: a.drive(Tween(begin: const Offset(0, 0.2), end: Offset.zero)), child: c)),
                          child: Text(text,
                              key: ValueKey(text),
                              textAlign: TextAlign.center,
                              style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
      ),
    );
  }
}
