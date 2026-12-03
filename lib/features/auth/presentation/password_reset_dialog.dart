import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/l10n/l10n.dart';
import '../../../app/services/auth/auth_service.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/widgets/app_feedback.dart';

/// Two steps: ask for a code by e-mail, then enter it with a new password.
Future<void> showPasswordResetDialog({String initialEmail = ''}) =>
    Get.dialog<void>(_PasswordResetDialog(initialEmail: initialEmail));

class _PasswordResetDialog extends StatefulWidget {
  const _PasswordResetDialog({required this.initialEmail});

  final String initialEmail;

  @override
  State<_PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<_PasswordResetDialog> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  AuthService get _auth => Get.find<AuthService>();

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!_codeSent) {
        await _auth.requestPasswordReset(_email.text);
        setState(() => _codeSent = true);
      } else {
        await _auth.resetPassword(
          email: _email.text,
          code: _code.text,
          password: _password.text,
        );
        Get.back<void>();
        AppFeedback.success(tr.authResetDone);
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr.authResetTitle),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_codeSent ? tr.authCodeSent : tr.authResetIntro),
              const SizedBox(height: 16),
              TextFormField(
                controller: _email,
                enabled: !_codeSent,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: tr.authEmail),
                validator: (v) => (v == null || !v.contains('@'))
                    ? tr.authEmailRequired
                    : null,
              ),
              if (_codeSent) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    labelText: tr.authCode,
                    counterText: '',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().length != 6) ? tr.authCode : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: tr.authNewPassword,
                    helperText: tr.authPasswordRules,
                  ),
                  validator: (v) =>
                      (v == null ||
                          v.length < 10 ||
                          !RegExp(r'[A-Za-z]').hasMatch(v) ||
                          !RegExp(r'\d').hasMatch(v))
                      ? tr.authPasswordRules
                      : null,
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Get.back<void>(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_codeSent ? tr.authResetTitle : tr.authSendCode),
        ),
      ],
    );
  }
}
