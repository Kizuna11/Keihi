// UC01: Register / Login screen.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/error_banner.dart';
import 'auth_errors.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController(), _email = TextEditingController(), _pass = TextEditingController();
  bool _register = false, _busy = false, _showPass = false;
  String? _emailError, _passError, _error;

  Future<void> _submit() async {
    final email = _email.text.trim();
    setState(() {
      _emailError = email.isEmpty ? 'Enter your email.' : null;
      _passError = _pass.text.isEmpty ? 'Enter your password.' : null;
      _error = null;
    });
    if (_emailError != null || _passError != null) return;
    setState(() => _busy = true);
    try {
      final auth = FirebaseAuth.instance;
      if (_register) {
        final c = await auth.createUserWithEmailAndPassword(email: email, password: _pass.text);
        await c.user?.updateDisplayName(_name.text.trim());
        await Repo.saveProfile({'name': _name.text.trim(), 'currency': 'MYR', 'monthlyBudget': 0.0});
      } else {
        await auth.signInWithEmailAndPassword(email: email, password: _pass.text);
      }
    } on FirebaseAuthException catch (e) {
      final (field, msg) = authError(e);
      if (mounted) {
        setState(() {
          if (field == AuthField.email) _emailError = msg;
          if (field == AuthField.password) _passError = msg;
          if (field == AuthField.other) _error = msg;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _clearErrors() {
    if (_emailError != null || _passError != null || _error != null) {
      setState(() => _emailError = _passError = _error = null);
    }
  }

  Widget _passwordField() => TextField(
      controller: _pass,
      obscureText: !_showPass,
      autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
      onChanged: (_) => _clearErrors(),
      onSubmitted: (_) => _busy ? null : _submit(),
      decoration: InputDecoration(
          labelText: 'Password',
          prefixIcon: const Icon(Icons.lock_outline),
          helperText: _register ? 'At least 6 characters' : null,
          errorText: _passError,
          errorMaxLines: 2,
          suffixIcon: IconButton(
            tooltip: _showPass ? 'Hide password' : 'Show password',
            icon: Icon(_showPass ? Icons.visibility_off : Icons.visibility),
            onPressed: () => setState(() => _showPass = !_showPass),
          )));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.l),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const _AppHeader(),
              const SizedBox(height: Space.xl),
              if (_register) ...[
                TextField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.person_outline))),
                const SizedBox(height: Space.m),
              ],
              TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  onChanged: (_) => _clearErrors(),
                  decoration: InputDecoration(
                      labelText: 'Email',
                      prefixIcon: const Icon(Icons.email_outlined),
                      errorText: _emailError)),
              const SizedBox(height: Space.m),
              _passwordField(),
              if (!_register)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                      onPressed: () => showResetPasswordDialog(context, _email.text),
                      child: const Text('Forgot password?')),
                )
              else
                const SizedBox(height: Space.m),
              if (_error != null) ...[
                ErrorBanner(_error!),
                const SizedBox(height: Space.m),
              ],
              const SizedBox(height: Space.s),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy ? const ButtonSpinner() : Text(_register ? 'Register' : 'Log in')),
              ),
              TextButton(
                  onPressed: () => setState(() {
                        _register = !_register;
                        _emailError = _passError = _error = null;
                      }),
                  child: Text(_register ? 'Have an account? Log in' : 'No account? Register')),
            ]),
          ),
        ),
      ),
    );
  }
}

/// App icon, name and tagline at the top of the login screen.
class _AppHeader extends StatelessWidget {
  const _AppHeader();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      // The real app icon (decorative: the name below says what it is).
      DecoratedBox(
        decoration: BoxDecoration(borderRadius: Radii.large, boxShadow: Shadows.floating(Theme.of(context).brightness)),
        child: ClipRRect(
          borderRadius: Radii.large,
          child: Image.asset('assets/icon/icon.png',
              width: 96, height: 96, cacheWidth: 288, excludeFromSemantics: true),
        ),
      ),
      const SizedBox(height: Space.m),
      Text('Keihi', style: Theme.of(context).textTheme.displaySmall),
      const SizedBox(height: Space.xs),
      Text('Track your spending from receipts',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
    ]);
  }
}
