import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/l10n/l10n.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/services/auth/auth_service.dart';
import '../../../app/services/auth/google_desktop_sign_in.dart';
import '../../../core/network/api_exceptions.dart';

/// Sign-in screen state. Restores a saved session first; while that runs the
/// form is hidden so a valid session never flashes the login form.
class LoginController extends GetxController {
  LoginController(this._auth);

  final AuthService _auth;

  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final formKey = GlobalKey<FormState>();

  final restoring = true.obs;
  final busy = false.obs;
  final googleBusy = false.obs;
  final obscure = true.obs;
  final googleEnabled = false.obs;
  final error = RxnString();

  @override
  void onInit() {
    super.onInit();
    _start();
  }

  Future<void> _start() async {
    if (_auth.status.value == AuthStatus.unknown) {
      await _auth.restore();
    }
    if (_auth.isSignedIn) {
      _continue();
      return;
    }
    error.value = _auth.sessionMessage.value != null
        ? tr.authSessionExpired
        : null;
    restoring.value = false;
    try {
      googleEnabled.value = await _auth.googleClientId() != null;
    } catch (_) {
      googleEnabled.value = false;
    }
  }

  Future<void> signIn() async {
    if (busy.value || !(formKey.currentState?.validate() ?? false)) return;
    busy.value = true;
    error.value = null;
    try {
      await _auth.signInWithPassword(
        emailController.text,
        passwordController.text,
      );
      passwordController.clear();
      _continue();
    } on ApiException catch (e) {
      error.value = e.message;
    } finally {
      busy.value = false;
    }
  }

  Future<void> signInWithGoogle() async {
    if (googleBusy.value) return;
    googleBusy.value = true;
    error.value = null;
    try {
      await _auth.signInWithGoogle(successHtml: _googleDonePage());
      _continue();
    } on GoogleSignInCancelled {
      error.value = googleEnabled.value
          ? tr.authGoogleCancelled
          : tr.authGoogleUnavailable;
    } on ApiException catch (e) {
      error.value = e.message;
    } catch (_) {
      error.value = tr.authGoogleCancelled;
    } finally {
      googleBusy.value = false;
    }
  }

  void togglePassword() => obscure.toggle();

  void openServerSettings() => Get.toNamed(Routes.settings);

  void _continue() => Get.offAllNamed(Routes.dashboard);

  String _googleDonePage() =>
      '<!DOCTYPE html><html><head><meta charset="utf-8"><title>CRM Softel</title></head>'
      '<body style="font-family:Arial,sans-serif;text-align:center;padding:60px;color:#0F172A">'
      '<h2 style="color:#009EE0">CRM Softel</h2><p>${const HtmlEscape().convert(tr.authGoogleDone)}</p></body></html>';

  // The text controllers are deliberately not disposed in onClose: GetX closes
  // this controller as soon as Get.offAllNamed runs, while the login page is
  // still rebuilding during its exit transition, and its fields would then
  // touch disposed controllers. Once the fields unmount they detach their
  // listeners, so the controllers are simply garbage-collected.
}
