import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:softel_crm/app/services/auth/auth_service.dart';
import 'package:softel_crm/app/services/auth/current_employee.dart';
import 'package:softel_crm/app/services/auth/google_desktop_sign_in.dart';
import 'package:softel_crm/app/services/auth/token_store.dart';
import 'package:softel_crm/app/services/owner_filter_service.dart';
import 'package:softel_crm/core/network/api_client.dart';
import 'package:softel_crm/core/network/api_exceptions.dart';

import '../helpers/fixtures.dart';
import '../helpers/mock_http_adapter.dart';

Map<String, dynamic> employeeJson({
  int id = 7,
  String role = 'employee',
  List<String> permissions = const ['records.view_all'],
}) => {
  'id': id,
  'name': 'Sara Benali',
  'role': role,
  'email': 'sara@softel.dz',
  'permissions': permissions,
};

void main() {
  late MockHttpAdapter adapter;
  late MemoryTokenStore store;
  late AuthService auth;
  late ApiClient api;

  setUp(() {
    adapter = MockHttpAdapter();
    store = MemoryTokenStore();
    late final AuthService service;
    api = ApiClient(
      baseUrl: testBaseUrl,
      timeout: const Duration(seconds: 2),
      httpClientAdapter: adapter,
      enableLogging: false,
      token: () => service.token,
      onUnauthorized: (m) => service.onSessionExpired(m),
    );
    service = AuthService(api: api, store: store);
    auth = service;
  });

  tearDown(Get.reset);

  group('session', () {
    test(
      'signing in with a password keeps the token in the secure store',
      () async {
        adapter.reply(
          'POST',
          '/auth/login',
          wrap({'token': '5|crm_abc', 'employee': employeeJson()}),
        );

        await auth.signInWithPassword(' Sara@Softel.dz ', 'Secret12345');

        expect(auth.isSignedIn, isTrue);
        expect(auth.employee.value?.name, 'Sara Benali');
        expect(store.token, '5|crm_abc');
        expect(
          adapter.lastTo('POST', '/auth/login').json['email'],
          'Sara@Softel.dz',
        );
      },
    );

    test('a wrong password leaves the employee signed out', () async {
      adapter.reply('POST', '/auth/login', {
        'success': false,
        'message': 'Incorrect e-mail or password.',
      }, status: 401);

      await expectLater(
        auth.signInWithPassword('a@b.c', 'nope'),
        throwsA(isA<ApiException>()),
      );
      expect(auth.isSignedIn, isFalse);
      expect(store.token, isNull);
    });

    test('a stored token is restored through /auth/me', () async {
      store.token = '5|crm_abc';
      adapter.reply('GET', '/auth/me', wrap(employeeJson()));

      await auth.restore();

      expect(auth.isSignedIn, isTrue);
      expect(
        adapter.lastTo('GET', '/auth/me').headers['Authorization'],
        'Bearer 5|crm_abc',
      );
    });

    test('a revoked token is forgotten on restore', () async {
      store.token = '5|crm_old';
      adapter.reply('GET', '/auth/me', {
        'success': false,
        'message': 'Please sign in.',
      }, status: 401);

      await auth.restore();

      expect(auth.status.value, AuthStatus.signedOut);
      expect(store.token, isNull);
    });

    test(
      'a server error on restore keeps the session (offline start)',
      () async {
        store.token = '5|crm_abc';
        adapter.reply('GET', '/auth/me', {
          'success': false,
          'message': 'Down',
        }, status: 503);

        await auth.restore();

        expect(auth.isSignedIn, isTrue);
        expect(store.token, '5|crm_abc');
      },
    );

    test('a 401 during work ends the session with a message', () async {
      auth.signInForTest(
        const CurrentEmployee(id: 7, name: 'Sara', role: 'employee'),
      );
      adapter.reply('GET', '/prospects', {
        'success': false,
        'message': 'Session ended.',
      }, status: 401);

      await expectLater(api.get('/prospects'), throwsA(isA<ApiException>()));

      expect(auth.status.value, AuthStatus.signedOut);
      expect(auth.sessionMessage.value, 'Session ended.');
    });

    test('sign-out revokes the token on the server and forgets it', () async {
      adapter.reply('POST', '/auth/logout', {'success': true, 'data': null});
      auth.signInForTest(
        const CurrentEmployee(id: 7, name: 'Sara', role: 'employee'),
        token: '5|crm_abc',
      );
      store.token = '5|crm_abc';

      await auth.signOut();

      expect(
        adapter.lastTo('POST', '/auth/logout').headers['Authorization'],
        'Bearer 5|crm_abc',
      );
      expect(auth.status.value, AuthStatus.signedOut);
      expect(store.token, isNull);
    });

    test('sign-out still forgets the token when offline', () async {
      auth.signInForTest(
        const CurrentEmployee(id: 7, name: 'Sara', role: 'employee'),
      );
      adapter.reply('POST', '/auth/logout', {'success': false}, status: 500);

      await auth.signOut();

      expect(auth.status.value, AuthStatus.signedOut);
    });
  });

  group('google desktop sign-in', () {
    test(
      'PKCE challenge is the unpadded base64url SHA-256 of the verifier',
      () {
        expect(
          GoogleDesktopSignIn.codeChallenge('softel-test-verifier'),
          'VIPLC9E2Ul0_iPxzLYmmPZKWPGKl3HJwO_TQxZTWcoo',
        );
      },
    );

    test('random verifiers use only unreserved characters', () {
      final v = GoogleDesktopSignIn.randomUrlSafe(64);
      expect(v, hasLength(64));
      expect(RegExp(r'^[A-Za-z0-9\-._~]+$').hasMatch(v), isTrue);
    });
  });

  group('employee filter', () {
    OwnerFilterService filterFor(List<String> permissions) {
      auth.signInForTest(
        CurrentEmployee(
          id: 7,
          name: 'Sara',
          role: 'employee',
          permissions: permissions,
        ),
      );
      adapter.reply(
        'GET',
        '/employees',
        wrap([employeeJson(), employeeJson(id: 9)]),
      );
      return Get.put(OwnerFilterService(api: api, auth: auth));
    }

    test('defaults to my records', () {
      expect(filterFor(['records.view_all']).owner.value, 'me');
    });

    test(
      'employees with "view all" may pick all, unassigned or a colleague',
      () {
        final filter = filterFor(['records.view_all']);
        filter.select('all');
        expect(filter.queryValue, 'all');
        filter.select('9');
        expect(filter.queryValue, '9');
        filter.select('unassigned');
        expect(filter.queryValue, 'unassigned');
      },
    );

    test('without "view all" every other choice falls back to my records', () {
      final filter = filterFor(const []);
      filter.select('all');
      expect(filter.queryValue, 'me');
      filter.select('9');
      expect(filter.queryValue, 'me');
      filter.select('7');
      expect(filter.queryValue, '7');
    });

    test('signing out resets the filter', () {
      final filter = filterFor(['records.view_all'])..select('all');
      auth.employee.value = null;
      expect(filter.owner.value, 'me');
    });
  });
}
