import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../app/l10n/l10n.dart';

/// Adds the JSON headers expected by Laravel (`Accept: application/json`
/// makes Laravel return JSON errors instead of HTML redirects).
class JsonHeadersInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['Accept'] = 'application/json';
    options.headers.putIfAbsent('Content-Type', () => 'application/json');
    handler.next(options);
  }
}

/// Sends the employee's API token (`Authorization: Bearer`) and reports a
/// 401 (expired or revoked token, deactivated account) so the app can return
/// to the sign-in screen. Sign-in endpoints themselves are excluded: a wrong
/// password there is not an expired session.
class AuthTokenInterceptor extends Interceptor {
  AuthTokenInterceptor(this._token, this._onUnauthorized);

  final String? Function() _token;
  final void Function(String? message)? _onUnauthorized;

  static const _publicPaths = ['auth/login', 'auth/google', 'auth/forgot-password', 'auth/reset-password'];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _token();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final path = err.requestOptions.path.replaceFirst(RegExp(r'^/+'), '');
    if (err.response?.statusCode == 401 && !_publicPaths.any(path.startsWith)) {
      final data = err.response?.data;
      _onUnauthorized?.call(data is Map ? data['message']?.toString() : null);
    }
    handler.next(err);
  }
}

/// Adds the employee filter (`owner=me|all|unassigned|{id}`) to the list and
/// statistics endpoints that support it. The CRM enforces who may use which
/// value; this only carries the user's choice.
class OwnerFilterInterceptor extends Interceptor {
  OwnerFilterInterceptor(this._owner);

  final String? Function() _owner;

  static const filteredPaths = {
    'prospects', 'customers', 'activities', 'follow-ups', 'interventions',
    'appointments', 'calendar', 'dashboard', 'analytics',
  };

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final owner = _owner();
    final path = options.path.replaceFirst(RegExp(r'^/+'), '').split('?').first;
    if (owner != null && options.method.toUpperCase() == 'GET' && filteredPaths.contains(path) && !options.queryParameters.containsKey('owner')) {
      options.queryParameters = {...options.queryParameters, 'owner': owner};
    }
    handler.next(options);
  }
}

/// Rejects 2xx responses whose body is not JSON (typically an Apache/IIS
/// welcome page when the configured URL points to the wrong place).
class JsonResponseGuardInterceptor extends Interceptor {
  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final data = response.data;
    final isEmpty = data == null || (data is String && data.trim().isEmpty);
    if (isEmpty || data is Map || data is List) {
      handler.next(response);
      return;
    }
    handler.reject(
      DioException(
        requestOptions: response.requestOptions,
        response: response,
        type: DioExceptionType.unknown,
        error: FormatException(tr.errNotJson),
      ),
    );
  }
}

/// Logs requests in debug builds only. Never logs in release builds.
class DebugLogInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint('[API] → ${options.method} ${options.uri}');
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (kDebugMode) {
      debugPrint(
        '[API] ← ${response.statusCode} ${response.requestOptions.method} '
        '${response.requestOptions.uri}',
      );
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint(
        '[API] ✗ ${err.type.name} ${err.response?.statusCode ?? ''} '
        '${err.requestOptions.method} ${err.requestOptions.uri}',
      );
    }
    handler.next(err);
  }
}
