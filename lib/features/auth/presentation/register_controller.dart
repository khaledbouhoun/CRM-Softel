import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/l10n/l10n.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/services/auth/auth_service.dart';
import '../../../app/services/auth/google_desktop_sign_in.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/widgets/app_feedback.dart';
import 'auth_widgets.dart';

/// Employee self-registration. The form only sends name, e-mail and
/// password: the server creates an "employee" account that an
/// administrator must approve before anyone can sign in with it.
class RegisterController extends GetxController {
  RegisterController(this._auth);

  final AuthService _auth;

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();
  final formKey = GlobalKey<FormState>();

  final busy = false.obs;
  final googleBusy = false.obs;
  final obscure = true.obs;
  final obscureConfirm = true.obs;
  final googleEnabled = false.obs;
  final registrationEnabled = true.obs;
  final passwordMinLength = 10.obs;
  final error = RxnString();

  @override
  void onInit() {
    super.onInit();
    final email = Get.arguments;
    if (email is String) emailController.text = email;
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    try {
      final config = await _auth.registrationConfig();
      registrationEnabled.value = config.enabled;
      passwordMinLength.value = config.passwordMinLength;
      if (!config.enabled) error.value = tr.authRegistrationClosed;
    } catch (_) {
      // Offline: the server checks again on submit.
    }
    try {
      googleEnabled.value = await _auth.googleClientId() != null;
    } catch (_) {
      googleEnabled.value = false;
    }
  }

  String? validateName(String? v) =>
      (v == null || v.trim().length < 2) ? tr.authNameRequired : null;

  String? validateEmail(String? v) =>
      (v == null || !isValidEmail(v)) ? tr.authEmailInvalid : null;

  String? validatePassword(String? v) =>
      (v == null || !isStrongPassword(v, passwordMinLength.value))
      ? tr.authPasswordRule(passwordMinLength.value)
      : null;

  String? validateConfirm(String? v) =>
      v != passwordController.text ? tr.authPasswordsDontMatch : null;

  Future<void> register() async {
    if (busy.value || !(formKey.currentState?.validate() ?? false)) return;
    busy.value = true;
    error.value = null;
    try {
      final message = await _auth.register(
        name: nameController.text,
        email: emailController.text,
        password: passwordController.text,
      );
      passwordController.clear();
      confirmController.clear();
      _pending(message);
    } on ApiException catch (e) {
      error.value = e.message;
    } finally {
      busy.value = false;
    }
  }

  Future<void> continueWithGoogle() async {
    if (googleBusy.value) return;
    googleBusy.value = true;
    error.value = null;
    try {
      await _auth.signInWithGoogle(successHtml: _googleDonePage());
      _continue();
    } on GoogleSignInCancelled {
      error.value = tr.authGoogleCancelled;
    } on ApiException catch (e) {
      // A first Google sign-in creates the account, pending approval.
      if (e.errorCode == 'ACCOUNT_PENDING_APPROVAL') {
        _pending(e.message);
      } else {
        error.value = e.message;
      }
    } catch (_) {
      error.value = tr.authGoogleCancelled;
    } finally {
      googleBusy.value = false;
    }
  }

  void togglePassword() => obscure.toggle();

  void toggleConfirm() => obscureConfirm.toggle();

  void backToSignIn() => Get.offNamed(Routes.login);

  /// Admin-created or already approved account (Google): straight in.
  void _continue() {
    final name = _auth.employee.value?.name ?? '';
    Get.offAllNamed(Routes.dashboard);
    AppFeedback.success(tr.authRegistered(name));
  }

  /// Account created, waiting for an administrator: back to sign-in.
  void _pending(String serverMessage) {
    Get.offNamed(Routes.login);
    AppFeedback.success(
      serverMessage.isNotEmpty ? serverMessage : tr.authRegisteredPending,
    );
  }

  String _googleDonePage() =>
      '<!DOCTYPE html><html><head><meta charset="utf-8"><title>CRM Softel</title></head>'
      '<body style="font-family:Arial,sans-serif;text-align:center;padding:60px;color:#0F172A">'
      '<h2 style="color:#009EE0">CRM Softel</h2><p>${const HtmlEscape().convert(tr.authGoogleDone)}</p></body></html>';

  // Text controllers are not disposed in onClose, for the same reason as
  // LoginController: the page still rebuilds during its exit transition.
}
