import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:softel_crm/app/l10n/l10n.dart';
import 'package:softel_crm/app/routes/app_routes.dart';
import 'package:softel_crm/app/services/auth/auth_service.dart';
import 'package:softel_crm/app/services/auth/token_store.dart';
import 'package:softel_crm/app/theme/app_theme.dart';
import 'package:softel_crm/features/auth/presentation/auth_widgets.dart';
import 'package:softel_crm/features/auth/presentation/register_page.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/mock_http_adapter.dart';

void main() {
  late MockHttpAdapter adapter;
  late MemoryTokenStore store;
  late AuthService auth;

  setUp(() {
    Get.testMode = true;
    L10n.current = AppLocales.english;
    adapter = MockHttpAdapter()
      ..reply(
        'GET',
        '/auth/registration/config',
        wrap({'enabled': true, 'password_min_length': 10}),
      )
      ..reply('GET', '/auth/google/config', wrap({'enabled': false}));
    store = MemoryTokenStore();
    auth = Get.put(
      AuthService(api: buildTestClient(adapter), store: store),
      permanent: true,
    );
  });

  tearDown(() {
    Get.reset();
    L10n.current = AppLocales.french;
  });

  Future<void> pumpRegister(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light(),
        initialRoute: Routes.register,
        getPages: [
          GetPage(name: Routes.register, page: () => const RegisterPage()),
          GetPage(name: Routes.login, page: () => const Text('LOGIN')),
          GetPage(name: Routes.dashboard, page: () => const Text('DASHBOARD')),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> fill(
    WidgetTester tester, {
    String name = 'Nadia Kaci',
    String email = 'nadia@example.com',
    String password = 'Correct-horse-42',
    String? confirm,
  }) async {
    await tester.enterText(find.byKey(const Key('register-name')), name);
    await tester.enterText(find.byKey(const Key('register-email')), email);
    await tester.enterText(
      find.byKey(const Key('register-password')),
      password,
    );
    await tester.enterText(
      find.byKey(const Key('register-confirm')),
      confirm ?? password,
    );
  }

  testWidgets('validates every field before calling the server', (
    tester,
  ) async {
    await pumpRegister(tester);

    await fill(
      tester,
      name: ' ',
      email: 'not-an-email',
      password: 'short',
      confirm: 'other',
    );
    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pumpAndSettle();

    expect(find.text(tr.authNameRequired), findsOneWidget);
    expect(find.text(tr.authEmailInvalid), findsOneWidget);
    expect(find.text(tr.authPasswordsDontMatch), findsOneWidget);
    // The rule is shown as helper text and again as the error.
    expect(find.text(tr.authPasswordRule(10)), findsOneWidget);
    expect(adapter.requests.where((r) => r.path == '/auth/register'), isEmpty);
  });

  testWidgets('creates a pending account and returns to sign-in', (
    tester,
  ) async {
    adapter.reply('POST', '/auth/register', {
      'success': true,
      'message': 'Awaiting approval.',
      'data': {
        'status': 'pending',
        'name': 'Nadia Kaci',
        'email': 'nadia@example.com',
      },
    }, status: 202);
    await pumpRegister(tester);

    await fill(tester);
    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Awaiting approval.'), findsOneWidget);
    await tester.pumpAndSettle();

    final body = adapter.lastTo('POST', '/auth/register').json;
    expect(body['email'], 'nadia@example.com');
    expect(body['password_confirmation'], 'Correct-horse-42');
    expect(
      body.keys.toSet().intersection({'role', 'permissions', 'is_active'}),
      isEmpty,
    );
    // Nobody is signed in: the account waits for an administrator.
    expect(auth.isSignedIn, isFalse);
    expect(store.token, isNull);
    expect(find.text('LOGIN'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('shows the server message for a duplicate address', (
    tester,
  ) async {
    adapter.reply('POST', '/auth/register', {
      'success': false,
      'message': 'An account already uses this e-mail address.',
      'error_code': 'EMAIL_TAKEN',
    }, status: 422);
    await pumpRegister(tester);

    await fill(tester);
    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('register-error')), findsOneWidget);
    expect(auth.isSignedIn, isFalse);
    expect(find.text('DASHBOARD'), findsNothing);
  });

  testWidgets('says so and disables the form when registration is off', (
    tester,
  ) async {
    adapter.reply(
      'GET',
      '/auth/registration/config',
      wrap({'enabled': false, 'password_min_length': 10}),
    );
    await pumpRegister(tester);

    expect(find.text(tr.authRegistrationClosed), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('register-submit')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('the password field can be shown and the link goes back', (
    tester,
  ) async {
    await pumpRegister(tester);

    EditableText field() => tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('register-password')),
        matching: find.byType(EditableText),
      ),
    );
    expect(field().obscureText, isTrue);
    await tester.tap(find.byTooltip(tr.authShowPassword).first);
    await tester.pump();
    expect(field().obscureText, isFalse);

    await tester.tap(find.byKey(const Key('register-back')));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN'), findsOneWidget);
  });

  test('e-mail and password rules match the server', () {
    expect(isValidEmail('x.y+crm@sub.domain.org'), isTrue);
    expect(isValidEmail('someone@gmail.com'), isTrue);
    for (final bad in ['a@', '@b.c', 'no-at.com', 'a@b', 'a b@c.d']) {
      expect(isValidEmail(bad), isFalse, reason: bad);
    }
    expect(isStrongPassword('Correct-horse-42', 10), isTrue);
    expect(isStrongPassword('short1', 10), isFalse);
    expect(isStrongPassword('onlyletterslong', 10), isFalse);
    expect(isStrongPassword('12345678901234', 10), isFalse);
  });
}
