import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:softel_crm/app/l10n/l10n.dart';
import 'package:softel_crm/app/services/auth/auth_service.dart';
import 'package:softel_crm/app/services/auth/token_store.dart';
import 'package:softel_crm/app/theme/app_theme.dart';
import 'package:softel_crm/features/auth/presentation/pending_accounts_dialog.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/mock_http_adapter.dart';

void main() {
  late MockHttpAdapter adapter;

  Map<String, dynamic> pending(int id, String name, {String via = 'self'}) => {
    'id': id,
    'name': name,
    'email': '${name.toLowerCase()}@example.com',
    'registered_via': via,
    'approval_status': 'pending',
    'created_at': '2026-12-06T09:30:00+01:00',
  };

  setUp(() {
    Get.testMode = true;
    L10n.current = AppLocales.english;
    adapter = MockHttpAdapter();
    Get.put(
      AuthService(api: buildTestClient(adapter), store: MemoryTokenStore()),
      permanent: true,
    );
  });

  tearDown(() {
    Get.reset();
    L10n.current = AppLocales.french;
  });

  Future<void> pumpDialog(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: PendingAccountsDialog()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lists pending accounts and approves one', (tester) async {
    adapter
      ..reply(
        'GET',
        '/employees',
        wrap([pending(5, 'Nadia'), pending(6, 'Karim', via: 'google')]),
      )
      ..reply('POST', '/employees/5/approve', wrap(pending(5, 'Nadia')));
    await pumpDialog(tester);

    expect(
      adapter.lastTo('GET', '/employees').query['approval_status'],
      'pending',
    );
    expect(find.text('Nadia'), findsOneWidget);
    expect(find.text('Karim'), findsOneWidget);

    await tester.tap(find.byKey(const Key('approve-5')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(tr.authApprovedNotice('Nadia')), findsOneWidget);
    await tester.pumpAndSettle();

    expect(adapter.lastTo('POST', '/employees/5/approve'), isNotNull);
    expect(find.byKey(const Key('pending-5')), findsNothing);
    expect(find.byKey(const Key('pending-6')), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('rejecting asks for confirmation first', (tester) async {
    adapter
      ..reply('GET', '/employees', wrap([pending(6, 'Karim')]))
      ..reply('POST', '/employees/6/reject', wrap(pending(6, 'Karim')));
    await pumpDialog(tester);

    await tester.tap(find.byKey(const Key('reject-6')));
    await tester.pumpAndSettle();
    expect(find.text(tr.authRejectTitle), findsOneWidget);
    expect(adapter.requests.where((r) => r.path.endsWith('/reject')), isEmpty);

    await tester.tap(find.widgetWithText(FilledButton, tr.authReject).last);
    await tester.pumpAndSettle();

    expect(adapter.lastTo('POST', '/employees/6/reject'), isNotNull);
    expect(find.text(tr.authPendingEmpty), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('says so when nothing is waiting', (tester) async {
    adapter.reply('GET', '/employees', wrap(<Map<String, dynamic>>[]));
    await pumpDialog(tester);

    expect(find.byKey(const Key('pending-empty')), findsOneWidget);
  });

  testWidgets('shows the server error with a retry', (tester) async {
    adapter.reply('GET', '/employees', {
      'success': false,
      'message': 'You do not have permission.',
    }, status: 403);
    await pumpDialog(tester);

    expect(find.byKey(const Key('pending-error')), findsOneWidget);
    expect(find.text(tr.actionRetry), findsOneWidget);
  });
}
