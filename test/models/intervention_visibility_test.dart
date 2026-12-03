import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:softel_crm/features/interventions/data/models/intervention.dart';
import 'package:softel_crm/features/interventions/presentation/dialogs/intervention_dialogs.dart';
import 'package:softel_crm/features/products/data/models/product_configurator.dart';
import 'package:softel_crm/l10n/app_localizations.dart';

void main() {
  group('intervention visibility & chat', () {
    test('employee intervention chat needs published + allow_customer_chat', () {
      Intervention parse(Map<String, dynamic> extra) => Intervention.fromJson({
        'id': 1, 'reference': 'INT-1', 'source': 'employee', 'title': 't', ...extra,
      });
      expect(parse({}).customerChatEnabled, isFalse);
      expect(parse({'is_published': true}).customerChatEnabled, isFalse);
      final open = parse({'is_published': true, 'allow_customer_chat': true});
      expect(open.allowCustomerChat, isTrue);
      expect(open.customerChatEnabled, isTrue);
      expect(open.copyWithMessages(const []).allowCustomerChat, isTrue);
      expect(
        Intervention.fromJson({'id': 2, 'reference': 'INT-2', 'source': 'customer', 'title': 't'}).customerChatEnabled,
        isTrue,
      );
    });

    test('payload never sends client chat for a group intervention', () {
      const single = InterventionPayload(typeId: 1, title: 't', description: 'd', customerIds: [4], isPublished: true, allowCustomerChat: true);
      expect(single.toJson()['is_published'], isTrue);
      expect(single.toJson()['allow_customer_chat'], isTrue);
      const group = InterventionPayload(typeId: 1, title: 't', description: 'd', customerIds: [4, 5], allowCustomerChat: true);
      expect(group.toJson()['allow_customer_chat'], isFalse);
      expect(group.toJson()['is_published'], isFalse);
    });

    testWidgets('chat switch is disabled and unchecked with several customers', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: VisibilitySwitches(
              isPublished: true,
              allowCustomerChat: true,
              canAllowChat: false,
              onPublished: (_) {},
              onChat: (_) {},
            ),
          ),
        ),
      );
      final chat = tester.widget<SwitchListTile>(find.byKey(const ValueKey('switch-allow-client-chat')));
      expect(chat.value, isFalse);
      expect(chat.onChanged, isNull);
      expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('switch-visible-to-client'))).onChanged, isNotNull);
    });
  });

  group('hybrid products', () {
    test('module carries its linked standalone product', () {
      final m = ProductModule.fromJson({
        'id': 3, 'code': 'paye', 'name': 'Paye', 'is_addon': true,
        'linked_product_id': 9, 'linked_product': {'id': 9, 'name': 'Paye'},
      });
      expect(m.linkedProductId, 9);
      expect(m.linkedProductName, 'Paye');
      expect(m.toJson()['linked_product_id'], 9);
      expect(m.withLinkedProduct(null).toJson()['linked_product_id'], isNull);
    });
  });
}
