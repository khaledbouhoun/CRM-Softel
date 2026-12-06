import 'package:flutter/material.dart';

import '../../../app/config/app_config.dart';
import '../../../app/theme/app_theme.dart';

/// Shared pieces of the sign-in and registration screens.
class AuthLogo extends StatelessWidget {
  const AuthLogo({super.key});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Image.asset('assets/branding/crm-softel-icon.png', width: 56, height: 56),
      const SizedBox(height: 8),
      Text(
        AppConfig.appName,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: BrandColors.primary, fontWeight: FontWeight.w800),
      ),
    ],
  );
}

class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({
    super.key,
    required this.message,
    this.bannerKey = const Key('login-error'),
  });

  final String message;
  final Key bannerKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: bannerKey,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: scheme.onErrorContainer, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Continue with Google" button with its waiting state.
class GoogleAuthButton extends StatelessWidget {
  const GoogleAuthButton({
    super.key,
    required this.busy,
    required this.label,
    required this.busyLabel,
    required this.onPressed,
  });

  final bool busy;
  final String label;
  final String busyLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: busy ? null : onPressed,
    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
    icon: busy
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Text(
            'G',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: BrandColors.primary,
            ),
          ),
    label: Text(busy ? busyLabel : label),
  );
}

/// "or" separator between the form and Google.
class AuthOrDivider extends StatelessWidget {
  const AuthOrDivider({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(child: Divider()),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          label,
          style: TextStyle(color: Theme.of(context).hintColor),
        ),
      ),
      const Expanded(child: Divider()),
    ],
  );
}

/// Same e-mail syntax check as the server (`email:rfc`, simplified).
bool isValidEmail(String value) => RegExp(
  r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$",
).hasMatch(value.trim());

/// Server rule: minimum length, at least one letter and one digit.
bool isStrongPassword(String value, int minLength) =>
    value.length >= minLength &&
    RegExp(r'\p{L}', unicode: true).hasMatch(value) &&
    RegExp(r'\d').hasMatch(value);
