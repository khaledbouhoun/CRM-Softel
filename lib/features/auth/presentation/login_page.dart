import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/l10n/l10n.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/services/auth/auth_service.dart';
import 'auth_widgets.dart';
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
                        const AuthLogo(),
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
                                const AuthLogo(),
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
                                  AuthErrorBanner(message: c.error.value!),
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
                                  AuthOrDivider(label: tr.authOr),
                                  const SizedBox(height: 16),
                                  GoogleAuthButton(
                                    key: const Key('login-google'),
                                    busy: c.googleBusy.value,
                                    label: tr.authContinueGoogle,
                                    busyLabel: tr.authGoogleWaiting,
                                    onPressed: c.signInWithGoogle,
                                  ),
                                ],
                                const SizedBox(height: 8),
                                _CreateAccountLink(
                                  email: () => c.emailController.text,
                                ),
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

/// "No account yet? Create an account", shown while the server accepts
/// self-registration (hidden if it is off or cannot be reached).
class _CreateAccountLink extends StatefulWidget {
  const _CreateAccountLink({required this.email});

  final String Function() email;

  @override
  State<_CreateAccountLink> createState() => _CreateAccountLinkState();
}

class _CreateAccountLinkState extends State<_CreateAccountLink> {
  late final Future<bool> _open = Get.find<AuthService>()
      .registrationConfig()
      .then((c) => c.enabled, onError: (_) => false);

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _open,
    builder: (context, snapshot) {
      if (snapshot.data != true) return const SizedBox.shrink();
      return Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            tr.authNoAccount,
            style: TextStyle(color: Theme.of(context).hintColor),
          ),
          TextButton(
            key: const Key('login-create-account'),
            onPressed: () =>
                Get.toNamed(Routes.register, arguments: widget.email().trim()),
            child: Text(tr.authCreateAccount),
          ),
        ],
      );
    },
  );
}
