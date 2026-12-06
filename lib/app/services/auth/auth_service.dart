import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:get/get.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/network/api_response.dart';
import 'current_employee.dart';
import 'google_desktop_sign_in.dart';
import 'token_store.dart';

enum AuthStatus { unknown, signedOut, signedIn }

/// A self-registered account waiting for an administrator.
class PendingAccount {
  const PendingAccount({
    required this.id,
    required this.name,
    required this.email,
    this.viaGoogle = false,
    this.registeredAt,
  });

  factory PendingAccount.fromJson(Map<String, dynamic> json) => PendingAccount(
    id: (json['id'] as num).toInt(),
    name: json['name']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    viaGoogle: json['registered_via'] == 'google',
    registeredAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
  );

  final int id;
  final String name;
  final String email;
  final bool viaGoogle;
  final DateTime? registeredAt;
}

class RegistrationConfig {
  const RegistrationConfig({
    required this.enabled,
    this.passwordMinLength = 10,
  });

  final bool enabled;
  final int passwordMinLength;
}

/// Employee session for the whole app: token storage, sign-in (password or
/// Google), session restore on start-up and sign-out.
///
/// The token itself is attached to requests by [AuthTokenInterceptor] and a
/// 401 from the API (expired/revoked token, deactivated account) ends the
/// session through [onSessionExpired]. Network failures never sign anyone
/// out: the stored token stays valid until the server says otherwise.
class AuthService extends GetxService {
  AuthService({
    required ApiClient api,
    TokenStore? store,
    GoogleDesktopSignIn? google,
  }) : _api = api,
       _store = store ?? SecureTokenStore(),
       _google = google ?? GoogleDesktopSignIn();

  final ApiClient _api;
  final TokenStore _store;
  final GoogleDesktopSignIn _google;

  final status = AuthStatus.unknown.obs;
  final employee = Rxn<CurrentEmployee>();

  /// Set when the session ended on the server side (shown on the login page).
  final sessionMessage = RxnString();

  String? _token;

  /// Read synchronously by the interceptor for every request.
  String? get token => _token;

  bool get isSignedIn => status.value == AuthStatus.signedIn;

  /// Called by the app after start-up. Keeps the stored session when the
  /// server cannot be reached (offline start); drops it only on a 401.
  Future<void> restore() async {
    _token = await _store.read();
    if (_token == null) {
      status.value = AuthStatus.signedOut;
      return;
    }
    try {
      await refreshProfile();
      status.value = AuthStatus.signedIn;
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        await _forget();
      } else {
        // Offline or server error: stay signed in with the cached token.
        status.value = AuthStatus.signedIn;
      }
    }
  }

  Future<void> refreshProfile() async {
    final body = await _api.get('/auth/me');
    employee.value = CurrentEmployee.fromJson(ApiResponse.object(body));
  }

  Future<void> signInWithPassword(String email, String password) async {
    final body = await _api.post(
      '/auth/login',
      data: {
        'email': email.trim(),
        'password': password,
        'device_name': _deviceName(),
      },
    );
    await _accept(ApiResponse.object(body));
  }

  /// Creates an employee account that waits for an administrator's
  /// approval: nobody is signed in. The server decides the role and
  /// permissions; nothing else is sent. Returns the server's message.
  Future<String> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final body = await _api.post(
      '/auth/register',
      data: {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
        'password_confirmation': password,
      },
    );
    return body is Map && body['message'] is String
        ? body['message'] as String
        : '';
  }

  /// Self-registered accounts awaiting approval (administrators only).
  Future<List<PendingAccount>> pendingAccounts() async {
    final body = await _api.get(
      '/employees',
      query: {'approval_status': 'pending'},
    );
    return ApiResponse.list(body, PendingAccount.fromJson);
  }

  Future<void> approveAccount(int id) => _api.post('/employees/$id/approve');

  Future<void> rejectAccount(int id) => _api.post('/employees/$id/reject');

  /// Whether the server accepts new accounts, and its password length.
  Future<RegistrationConfig> registrationConfig() async {
    final data = ApiResponse.object(
      await _api.get('/auth/registration/config'),
    );
    return RegistrationConfig(
      enabled: data['enabled'] == true,
      passwordMinLength: (data['password_min_length'] as num?)?.toInt() ?? 10,
    );
  }

  /// Null when the server has no Google client configured.
  Future<String?> googleClientId() async {
    final data = ApiResponse.object(await _api.get('/auth/google/config'));
    return data['enabled'] == true ? data['client_id']?.toString() : null;
  }

  Future<void> signInWithGoogle({required String successHtml}) async {
    final clientId = await googleClientId();
    if (clientId == null) throw const GoogleSignInCancelled();
    final grant = await _google.authorize(
      clientId: clientId,
      successHtml: successHtml,
    );
    final body = await _api.post(
      '/auth/google',
      data: {
        'code': grant.code,
        'code_verifier': grant.codeVerifier,
        'redirect_uri': grant.redirectUri,
        'device_name': _deviceName(),
      },
    );
    await _accept(ApiResponse.object(body));
  }

  Future<void> requestPasswordReset(String email) =>
      _api.post('/auth/forgot-password', data: {'email': email.trim()});

  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
  }) => _api.post(
    '/auth/reset-password',
    data: {
      'email': email.trim(),
      'code': code.trim(),
      'password': password,
      'password_confirmation': password,
    },
  );

  /// The server keeps this device signed in and signs out the others.
  Future<void> changePassword({
    required String current,
    required String password,
  }) => _api.post(
    '/auth/change-password',
    data: {
      'current_password': current,
      'password': password,
      'password_confirmation': password,
    },
  );

  /// Revokes the token on the server (best effort) and forgets it locally.
  Future<void> signOut() async {
    try {
      if (_token != null) await _api.post('/auth/logout');
    } catch (_) {
      // Offline: the token is still forgotten here and expires on the server.
    }
    await _forget();
  }

  /// 401 from any request: the token expired or was revoked.
  Future<void> onSessionExpired(String? message) async {
    if (status.value != AuthStatus.signedIn) return;
    sessionMessage.value = message;
    await _forget();
  }

  /// Tests only: a signed-in session without a server round trip.
  @visibleForTesting
  void signInForTest(CurrentEmployee who, {String token = '1|crm_test'}) {
    _token = token;
    employee.value = who;
    status.value = AuthStatus.signedIn;
  }

  Future<void> _accept(Map<String, dynamic> data) async {
    final token = data['token']?.toString();
    if (token == null || token.isEmpty) {
      throw const UnexpectedResponseException(
        'The server did not return a session token.',
      );
    }
    _token = token;
    await _store.write(token);
    employee.value = CurrentEmployee.fromJson(
      Map<String, dynamic>.from(data['employee'] as Map),
    );
    sessionMessage.value = null;
    status.value = AuthStatus.signedIn;
  }

  Future<void> _forget() async {
    _token = null;
    employee.value = null;
    await _store.clear();
    status.value = AuthStatus.signedOut;
  }

  static String _deviceName() {
    try {
      final host = Platform.localHostname;
      return host.isEmpty ? 'CRM Softel desktop' : 'CRM Softel – $host';
    } catch (_) {
      return 'CRM Softel desktop';
    }
  }
}
