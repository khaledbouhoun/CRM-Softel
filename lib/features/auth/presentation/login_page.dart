import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/config/app_config.dart';
import '../../../app/l10n/l10n.dart';
import '../../../app/services/auth/auth_service.dart';
import '../../../app/theme/app_theme.dart';
import 'login_controller.dart';
import 'password_reset_dialog.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.put(LoginController(Get.find<AuthService>()));
    final theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Obx(
              () => c.restoring.value
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const _Logo(),
                        const SizedBox(height: 24),
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(
                          tr.authRestoring,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    )
                  : Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 28, 28, 20),
                        child: Form(
                          key: c.formKey,
                          child: AutofillGroup(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const _Logo(),
                                const SizedBox(height: 16),
                                Text(
                                  tr.authTitle,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  tr.authSubtitle,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.hintColor,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                if (c.error.value != null) ...[
                                  _ErrorBanner(message: c.error.value!),
                                  const SizedBox(height: 16),
                                ],
                                TextFormField(
                                  key: const Key('login-email'),
                                  controller: c.emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: const [
                                    AutofillHints.email,
                                    AutofillHints.username,
                                  ],
                                  textInputAction: TextInputAction.next,
                                  decoration: InputDecoration(
                                    labelText: tr.authEmail,
                                    prefixIcon: const Icon(
                                      Icons.alternate_email,
                                    ),
                                  ),
                                  validator: (v) =>
                                      (v == null || !v.contains('@'))
                                      ? tr.authEmailRequired
                                      : null,
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  key: const Key('login-password'),
                                  controller: c.passwordController,
                                  obscureText: c.obscure.value,
                                  autofillHints: const [AutofillHints.password],
                                  onFieldSubmitted: (_) => c.signIn(),
                                  decoration: InputDecoration(
                                    labelText: tr.authPassword,
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      tooltip: c.obscure.value
                                          ? tr.authShowPassword
                                          : tr.authHidePassword,
                                      icon: Icon(
                                        c.obscure.value
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                      onPressed: c.togglePassword,
                                    ),
                                  ),
                                  validator: (v) => (v == null || v.isEmpty)
                                      ? tr.authPasswordRequired
                                      : null,
                                ),
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: TextButton(
                                    onPressed: () => showPasswordResetDialog(
                                      initialEmail: c.emailController.text,
                                    ),
                                    child: Text(tr.authForgot),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                FilledButton(
                                  key: const Key('login-submit'),
                                  onPressed: c.busy.value ? null : c.signIn,
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size.fromHeight(46),
                                  ),
                                  child: c.busy.value
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(tr.authSignIn),
                                ),
                                if (c.googleEnabled.value) ...[
                                  const SizedBox(height: 16),
                                  Row(
                                    children: [
                                      const Expanded(child: Divider()),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: Text(
                                          tr.authOr,
                                          style: TextStyle(
                                            color: theme.hintColor,
                                          ),
                                        ),
                                      ),
                                      const Expanded(child: Divider()),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  OutlinedButton.icon(
                                    key: const Key('login-google'),
                                    onPressed: c.googleBusy.value
                                        ? null
                                        : c.signInWithGoogle,
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size.fromHeight(46),
                                    ),
                                    icon: c.googleBusy.value
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Text(
                                            'G',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 18,
                                              color: BrandColors.primary,
                                            ),
                                          ),
                                    label: Text(
                                      c.googleBusy.value
                                          ? tr.authGoogleWaiting
                                          : tr.authContinueGoogle,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                TextButton.icon(
                                  onPressed: c.openServerSettings,
                                  icon: const Icon(
                                    Icons.dns_outlined,
                                    size: 18,
                                  ),
                                  label: Text(tr.authServerSettings),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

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

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('login-error'),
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
