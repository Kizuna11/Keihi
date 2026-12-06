// UC01: Register / Login screen.
import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/mascot.dart';
import '../../widgets/morph_button.dart';
import 'auth_errors.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final _name = TextEditingController(), _email = TextEditingController(), _pass = TextEditingController();
  bool _register = false, _busy = false, _showPass = false;
  String? _emailError, _passError, _error;
  // Look and feel only: which field has focus (for the mascot), a gentle shake on an error, and the check on success.
  final _nameFocus = FocusNode(), _emailFocus = FocusNode(), _passFocus = FocusNode();
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
  bool _done = false;

  @override
  void initState() {
    super.initState();
    for (final f in [_nameFocus, _emailFocus, _passFocus]) {
      f.addListener(_refresh);
    }
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    for (final f in [_nameFocus, _emailFocus, _passFocus]) {
      f.dispose();
    }
    _shake.dispose();
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  bool get _hasError => _emailError != null || _passError != null || _error != null;

  /// Hides its eyes while the password is typed (peeks when it is shown), reads along while the other fields are
  /// typed, looks worried after an error and winks on success.
  MascotExpression get _mood {
    if (_done) return MascotExpression.wink;
    if (_hasError) return MascotExpression.worried;
    if (_passFocus.hasFocus) return _showPass ? MascotExpression.reading : MascotExpression.hiding;
    if (_emailFocus.hasFocus || _nameFocus.hasFocus) return MascotExpression.reading;
    return MascotExpression.idle;
  }

  void _shakeIfError() {
    if (!_hasError || !mounted || MediaQuery.disableAnimationsOf(context)) return;
    HapticFeedback.lightImpact();
    _shake.forward(from: 0);
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    setState(() {
      _emailError = email.isEmpty ? 'Enter your email.' : null;
      _passError = _pass.text.isEmpty ? 'Enter your password.' : null;
      _error = null;
    });
    if (_emailError != null || _passError != null) return _shakeIfError();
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
      if (mounted) setState(() => _done = true); // the check and the wink, while the app fades in
    } on FirebaseAuthException catch (e) {
      final (field, msg) = authError(e);
      if (mounted) {
        setState(() {
          if (field == AuthField.email) _emailError = msg;
          if (field == AuthField.password) _passError = msg;
          if (field == AuthField.other) _error = msg;
        });
        _shakeIfError();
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
      focusNode: _passFocus,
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The header runs under the status bar, so its icons follow the header's brightness.
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SingleChildScrollView(
          child: Column(children: [
            _AppHeader(mood: _mood),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.l),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  // A short side-to-side shake when something is wrong.
                  child: AnimatedBuilder(
                    animation: _shake,
                    builder: (context, child) => Transform.translate(
                        offset: Offset(math.sin(_shake.value * math.pi * 6) * 10 * (1 - _shake.value), 0),
                        child: child),
                    child: _form(),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _form() => Column(mainAxisSize: MainAxisSize.min, children: [
        if (_register) ...[
          TextField(
              controller: _name,
              focusNode: _nameFocus,
              decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.person_outline))),
          const SizedBox(height: Space.m),
        ],
        TextField(
            controller: _email,
            focusNode: _emailFocus,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            onChanged: (_) => _clearErrors(),
            decoration: InputDecoration(
                labelText: 'Email', prefixIcon: const Icon(Icons.email_outlined), errorText: _emailError)),
        const SizedBox(height: Space.m),
        _passwordField(),
        if (!_register)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
                onPressed: () => showResetPasswordDialog(context, _email.text), child: const Text('Forgot password?')),
          )
        else
          const SizedBox(height: Space.m),
        if (_error != null) ...[
          ErrorBanner(_error!),
          const SizedBox(height: Space.m),
        ],
        const SizedBox(height: Space.s),
        MorphButton(
          state: _done ? MorphState.done : (_busy ? MorphState.busy : MorphState.idle),
          label: _register ? 'Register' : 'Log in',
          busyLabel: _register ? 'Registering' : 'Logging in',
          doneLabel: _register ? 'Registered' : 'Logged in',
          onPressed: _submit,
        ),
        TextButton(
            onPressed: () => setState(() {
                  _register = !_register;
                  _emailError = _passError = _error = null;
                }),
            child: Text(_register ? 'Have an account? Log in' : 'No account? Register')),
      ]);
}

/// The curved yellow header at the top of the login screen: the mascot (reacting to the form), the name and tagline.
class _AppHeader extends StatelessWidget {
  final MascotExpression mood;
  const _AppHeader({required this.mood});

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    final tt = Theme.of(context).textTheme;
    return ClipPath(
      clipper: const _CurveClipper(),
      child: DecoratedBox(
        decoration: BoxDecoration(
            gradient: LinearGradient(colors: brand.hero, begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              Space.l, MediaQuery.paddingOf(context).top + Space.xl, Space.l, Space.xl + _CurveClipper.depth),
          child: Center(
            child: Column(children: [
              Mascot(size: 96, expression: mood),
              const SizedBox(height: Space.m),
              Text('Keihi', style: tt.displaySmall?.copyWith(color: brand.onHero)),
              const SizedBox(height: Space.xs),
              Text('Track your spending from receipts',
                  textAlign: TextAlign.center, style: tt.bodyLarge?.copyWith(color: brand.onHero)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A gentle downward curve along the bottom edge.
class _CurveClipper extends CustomClipper<Path> {
  const _CurveClipper();
  static const depth = 40.0;

  @override
  Path getClip(Size size) => Path()
    ..lineTo(0, size.height - depth)
    ..quadraticBezierTo(size.width / 2, size.height + depth, size.width, size.height - depth)
    ..lineTo(size.width, 0)
    ..close();

  @override
  bool shouldReclip(_CurveClipper old) => false;
}
