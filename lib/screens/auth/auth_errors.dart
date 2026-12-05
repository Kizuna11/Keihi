// Firebase Auth helpers shared by the login and change-password screens: error messages and password reset.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Which field a Firebase Auth error belongs to, and a plain message for it.
enum AuthField { email, password, other }

(AuthField, String) authError(FirebaseAuthException e) => switch (e.code) {
      // Firebase reports 'invalid-credential' for both a wrong password and an unknown email,
      // so it can't reveal which emails have accounts.
      'invalid-credential' || 'invalid-login-credentials' =>
        (AuthField.password, 'Wrong email or password. Check them and try again.'),
      'wrong-password' => (AuthField.password, 'Incorrect password. Try again or reset it.'),
      'user-not-found' => (AuthField.email, 'No account uses this email. Register instead?'),
      'invalid-email' => (AuthField.email, 'Enter a valid email address.'),
      'missing-email' => (AuthField.email, 'Enter your email.'),
      'email-already-in-use' => (AuthField.email, 'An account already uses this email. Log in instead.'),
      'missing-password' => (AuthField.password, 'Enter your password.'),
      'weak-password' || 'password-does-not-meet-requirements' =>
        (AuthField.password, 'Password is too weak. Use at least 6 characters.'),
      'user-disabled' => (AuthField.other, 'This account has been disabled.'),
      'too-many-requests' => (AuthField.other, 'Too many attempts. Wait a few minutes or reset your password.'),
      'network-request-failed' => (AuthField.other, 'No internet connection. Check it and try again.'),
      _ => (AuthField.other, e.message ?? 'Something went wrong. Please try again.'),
    };

/// Sends a Firebase password reset email after confirming the address with the user.
Future<void> showResetPasswordDialog(BuildContext context, String email) async {
  final ctl = TextEditingController(text: email.trim());
  String? error;
  var busy = false;
  final sentTo = await showDialog<String>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => AlertDialog(
        title: const Text('Reset password'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text("Enter your account's email. We'll send you a link to set a new password."),
          const SizedBox(height: 16),
          TextField(
            controller: ctl,
            autofocus: ctl.text.isEmpty,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
                labelText: 'Email', prefixIcon: const Icon(Icons.email_outlined), errorText: error),
            onChanged: (_) => setState(() => error = null),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    final e = ctl.text.trim();
                    if (e.isEmpty) return setState(() => error = 'Enter your email.');
                    setState(() => busy = true);
                    try {
                      await FirebaseAuth.instance.sendPasswordResetEmail(email: e);
                      if (c.mounted) Navigator.pop(c, e);
                    } on FirebaseAuthException catch (ex) {
                      setState(() {
                        busy = false;
                        error = authError(ex).$2;
                      });
                    }
                  },
            child: const Text('Send link'),
          ),
        ],
      ),
    ),
  );
  if (sentTo == null || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.mark_email_read_outlined),
      title: const Text('Check your email'),
      content: Text('If an account exists for $sentTo, we sent a link to reset the password. '
          'Open it, choose a new password, then log in here. Check your spam folder if you can\'t find it.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
    ),
  );
}
