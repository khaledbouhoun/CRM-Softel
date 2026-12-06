import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/l10n/l10n.dart';
import '../../../app/services/auth/auth_service.dart';
import 'auth_widgets.dart';
import 'register_controller.dart';

class RegisterPage extends StatelessWidget {
  const RegisterPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.put(RegisterController(Get.find<AuthService>()));
    final theme = Theme.of(context);

    Widget visibility(RxBool obscure, VoidCallback toggle) => IconButton(
      tooltip: obscure.value ? tr.authShowPassword : tr.authHidePassword,
      icon: Icon(
        obscure.value
            ? Icons.visibility_outlined
            : Icons.visibility_off_outlined,
      ),
      onPressed: toggle,
    );

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 28, 28, 20),
                child: Obx(
                  () => Form(
                    key: c.formKey,
                    child: AutofillGroup(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const AuthLogo(),
                          const SizedBox(height: 16),
                          Text(
                            tr.authRegisterTitle,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tr.authRegisterPendingSubtitle,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.hintColor,
                            ),
                          ),
                          const SizedBox(height: 24),
                          if (c.error.value != null) ...[
                            AuthErrorBanner(
                              message: c.error.value!,
                              bannerKey: const Key('register-error'),
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            key: const Key('register-name'),
                            controller: c.nameController,
                            autofillHints: const [AutofillHints.name],
                            textInputAction: TextInputAction.next,
                            maxLength: 100,
                            decoration: InputDecoration(
                              labelText: tr.authFullName,
                              prefixIcon: const Icon(Icons.person_outline),
                              counterText: '',
                            ),
                            validator: c.validateName,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('register-email'),
                            controller: c.emailController,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: tr.authEmail,
                              prefixIcon: const Icon(Icons.alternate_email),
                            ),
                            validator: c.validateEmail,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('register-password'),
                            controller: c.passwordController,
                            obscureText: c.obscure.value,
                            autofillHints: const [AutofillHints.newPassword],
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: tr.authPassword,
                              helperText: tr.authPasswordRule(
                                c.passwordMinLength.value,
                              ),
                              helperMaxLines: 2,
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: visibility(
                                c.obscure,
                                c.togglePassword,
                              ),
                            ),
                            validator: c.validatePassword,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('register-confirm'),
                            controller: c.confirmController,
                            obscureText: c.obscureConfirm.value,
                            autofillHints: const [AutofillHints.newPassword],
                            onFieldSubmitted: (_) => c.register(),
                            decoration: InputDecoration(
                              labelText: tr.authConfirmPassword,
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: visibility(
                                c.obscureConfirm,
                                c.toggleConfirm,
                              ),
                            ),
                            validator: c.validateConfirm,
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            key: const Key('register-submit'),
                            onPressed:
                                c.busy.value || !c.registrationEnabled.value
                                ? null
                                : c.register,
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
                                : Text(tr.authRegisterSubmit),
                          ),
                          if (c.googleEnabled.value &&
                              c.registrationEnabled.value) ...[
                            const SizedBox(height: 16),
                            AuthOrDivider(label: tr.authOr),
                            const SizedBox(height: 16),
                            GoogleAuthButton(
                              key: const Key('register-google'),
                              busy: c.googleBusy.value,
                              label: tr.authContinueGoogle,
                              busyLabel: tr.authGoogleWaiting,
                              onPressed: c.continueWithGoogle,
                            ),
                          ],
                          const SizedBox(height: 12),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                tr.authHaveAccount,
                                style: TextStyle(color: theme.hintColor),
                              ),
                              TextButton(
                                key: const Key('register-back'),
                                onPressed: c.backToSignIn,
                                child: Text(tr.authBackToSignIn),
                              ),
                            ],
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
