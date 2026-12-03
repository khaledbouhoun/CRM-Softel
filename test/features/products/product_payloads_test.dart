import 'package:flutter_test/flutter_test.dart';
import 'package:softel_crm/features/customers/data/models/customer_models.dart';
import 'package:softel_crm/features/products/data/models/product_configurator.dart';
import 'package:softel_crm/features/products/domain/product_config_rules.dart';
import 'package:softel_crm/features/prospects/data/models/prospect_requests.dart';

import '../../helpers/gestcom_fixture.dart';

void main() {
  final catalog = gestcomConfigurator();
  final standardA = ProductConfigRules.initial(catalog, 'standard');

  test('ProspectPayload sends product_configurations only for chosen products', () {
    final json = ProspectPayload(
      companyName: 'Atlas',
      productIds: const [9],
      productConfigurations: {9: standardA, 4: standardA},
    ).toJson(isCreate: true);

    final list = json['product_configurations'] as List;
    expect(list, hasLength(1));
    expect((list.single as Map)['product_id'], 9);
    expect(((list.single as Map)['configuration'] as Map)['plan'], 'standard');
  });

  test('ProspectPayload without configurations is unchanged', () {
    final json = const ProspectPayload(companyName: 'Atlas').toJson(isCreate: false);
    expect(json.containsKey('product_configurations'), isFalse);
    expect(json['product_ids'], isEmpty);
  });

  test('ConvertPayload carries the licence of purchased configurable products', () {
    final json = ConvertPayload(
      productIds: const [9],
      productConfigurations: {9: standardA},
    ).toJson();
    expect((json['product_configurations'] as List).single['product_id'], 9);
    expect(const ConvertPayload().toJson(), {'product_ids': <int>[], 'workstations_count': 1, 'dossiers_count': 1});
  });

  test('configurator round-trips through toJson for the admin editor', () {
    final back = ProductConfigurator.fromJson(catalog.toJson());
    expect(back.plans.map((p) => p.code), ['basic', 'standard', 'full']);
    expect(back.plan('standard')!.rule('stock')!.isRequired, isFalse);
    expect(back.module('importation')!.inheritPlanVariant, isTrue);
  });
}
