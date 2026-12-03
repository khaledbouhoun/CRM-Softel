import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:url_launcher/url_launcher.dart';

/// Result of the browser step: the CRM server exchanges it with Google (it
/// holds the client secret) and verifies the identity itself.
class GoogleAuthorization {
  const GoogleAuthorization({
    required this.code,
    required this.codeVerifier,
    required this.redirectUri,
  });

  final String code;
  final String codeVerifier;
  final String redirectUri;
}

class GoogleSignInCancelled implements Exception {
  const GoogleSignInCancelled();
}

/// Google sign-in for a desktop app (RFC 8252): opens the system browser on
/// Google's consent page and receives the authorization code on a one-shot
/// loopback HTTP server (127.0.0.1, random port), protected by PKCE and a
/// random `state`.
class GoogleDesktopSignIn {
  GoogleDesktopSignIn({Future<bool> Function(Uri)? openBrowser})
    : _openBrowser =
          openBrowser ??
          ((uri) => launchUrl(uri, mode: LaunchMode.externalApplication));

  final Future<bool> Function(Uri) _openBrowser;

  static const _timeout = Duration(minutes: 3);

  Future<GoogleAuthorization> authorize({
    required String clientId,
    required String successHtml,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final redirectUri = 'http://127.0.0.1:${server.port}/callback';
    final verifier = randomUrlSafe(64);
    final state = randomUrlSafe(24);

    final authUri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'scope': 'openid email profile',
      'code_challenge': codeChallenge(verifier),
      'code_challenge_method': 'S256',
      'state': state,
      'prompt': 'select_account',
    });

    try {
      if (!await _openBrowser(authUri)) throw const GoogleSignInCancelled();

      await for (final request in server.timeout(
        _timeout,
        onTimeout: (sink) => sink.close(),
      )) {
        if (request.uri.path != '/callback') {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          continue;
        }
        final params = request.uri.queryParameters;
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.html
          ..write(successHtml);
        await request.response.close();

        final code = params['code'];
        if (params['state'] != state || code == null || code.isEmpty) {
          throw const GoogleSignInCancelled();
        }
        return GoogleAuthorization(
          code: code,
          codeVerifier: verifier,
          redirectUri: redirectUri,
        );
      }
      throw const GoogleSignInCancelled();
    } finally {
      await server.close(force: true);
    }
  }

  static String randomUrlSafe(int length) {
    final random = Random.secure();
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    return List.generate(
      length,
      (_) => chars[random.nextInt(chars.length)],
    ).join();
  }

  static String codeChallenge(String verifier) => base64Url
      .encode(sha256.convert(ascii.encode(verifier)).bytes)
      .replaceAll('=', '');
}
