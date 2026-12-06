// Change password screen: re-checks the current password, then sets a new one.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/error_banner.dart';
import 'auth_errors.dart';

/// Firebase needs a recent sign-in to change a password, so the current password is checked first.
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});
  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _current = TextEditingController(), _new = TextEditingController(), _confirm = TextEditingController();
  String? _currentError, _newError, _confirmError, _error;
  bool _busy = false, _show = false;

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _currentError = _current.text.isEmpty ? 'Enter your current password.' : null;
      _newError = _new.text.length < 6
          ? 'Use at least 6 characters.'
          : _new.text == _current.text
              ? 'Choose a password different from your current one.'
              : null;
      _confirmError = _confirm.text != _new.text ? 'Passwords don\'t match.' : null;
      _error = null;
    });
    if (_currentError != null || _newError != null || _confirmError != null) return;
    final user = FirebaseAuth.instance.currentUser!;
    setState(() => _busy = true);
    try {
      await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: user.email!, password: _current.text));
    } on FirebaseAuthException catch (e) {
      final (field, msg) = authError(e);
      if (mounted) {
        setState(() {
          _busy = false;
          // A wrong password here is always the current one.
          field == AuthField.other
              ? _error = msg
              : _currentError =
                  e.code == 'invalid-credential' || e.code == 'wrong-password' ? 'Incorrect current password.' : msg;
        });
      }
      return;
    }
    try {
      await user.updatePassword(_new.text);
      if (!mounted) return;
      showSnack(context, 'Password changed');
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      final (field, msg) = authError(e);
      if (mounted) {
        setState(() {
          _busy = false;
          field == AuthField.password ? _newError = msg : _error = msg;
        });
      }
    }
  }

  Widget _field(TextEditingController c, String label, String? error, {String? helper, bool last = false}) =>
      TextField(
        controller: c,
        obscureText: !_show,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onSubmitted: last ? (_) => _busy ? null : _save() : null,
        onChanged: (_) {
          if (error != null || _error != null) {
            setState(() => _currentError = _newError = _confirmError = _error = null);
          }
        },
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.lock_outline),
          helperText: helper,
          errorText: error,
          errorMaxLines: 2,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: ListView(padding: const EdgeInsets.all(Space.m), children: [
        _field(_current, 'Current password', _currentError),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
              onPressed: () => showResetPasswordDialog(context, FirebaseAuth.instance.currentUser?.email ?? ''),
              child: const Text('Forgot current password?')),
        ),
        _field(_new, 'New password', _newError, helper: 'At least 6 characters'),
        const SizedBox(height: Space.m),
        _field(_confirm, 'Confirm new password', _confirmError, last: true),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _show,
          onChanged: (v) => setState(() => _show = v ?? false),
          title: const Text('Show passwords'),
        ),
        if (_error != null) ...[
          ErrorBanner(_error!),
          const SizedBox(height: Space.m),
        ],
        const SizedBox(height: Space.s),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy ? const ButtonSpinner() : const Text('Change password'),
        ),
      ]),
    );
  }
}
