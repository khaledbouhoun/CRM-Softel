import 'package:flutter_test/flutter_test.dart';
import 'package:softel_crm/features/products/data/models/product.dart';
import 'package:softel_crm/features/products/data/models/product_configurator.dart';
import 'package:softel_crm/features/products/domain/product_config_rules.dart';

import '../../helpers/gestcom_fixture.dart';

List<String> codes(List<ModuleSelection> l) => [for (final s in l) s.code];

void main() {
  late ProductConfigurator catalog;

  setUp(() => catalog = gestcomConfigurator());

  ProductConfiguration standard(String variant) => ProductConfigRules.setVariants(
    catalog,
    ProductConfigRules.initial(catalog, 'standard'),
    [variant],
  );

  group('models', () {
    test('Product parses the configurator and a saved configuration', () {
      final p = Product.fromJson({
        'id': 1,
        'name': 'GestCom',
        'configurator': gestcomConfiguratorJson(),
        'configuration': {
          'plan': 'standard',
          'plan_name': 'Standard',
          'variants': ['A'],
          'modules': [
            {'code': 'achat', 'level': 'standard', 'variants': ['A'], 'name': 'Achat'},
          ],
          'addons': [
            {'code': 'importation', 'level': null, 'variants': ['A']},
          ],
        },
      });
      expect(p.isConfigurable, isTrue);
      expect(p.configurator.plans.map((e) => e.code), ['basic', 'standard', 'full']);
      expect(p.configurator.plan('full')!.variantMode, PlanVariantMode.all);
      expect(p.configuration!.plan, 'standard');
      expect(p.configuration!.addons.single.variants, ['A']);
    });

    test('a classic product is not configurable', () {
      final p = Product.fromJson({'id': 2, 'name': 'Plain'});
      expect(p.isConfigurable, isFalse);
      expect(p.configuration, isNull);
    });

    test('configuration toJson carries only what the server needs', () {
      final c = ProductConfigRules.initial(catalog, 'basic');
      expect(c.toJson()['plan'], 'basic');
      expect(c.toJson()['modules'], hasLength(4));
      expect((c.toJson()['modules'] as List).first.keys, {'code', 'level', 'variants'});
    });
  });

  group('Basic', () {
    test('has the four core modules in low mode, no variant, no add-ons', () {
      final c = ProductConfigRules.initial(catalog, 'basic');
      expect(codes(c.modules), ['achat', 'vente', 'tresorerie', 'stock']);
      expect(c.modules.map((m) => m.level).toSet(), {'low'});
      expect(c.variants, isEmpty);
      expect(c.addons, isEmpty);
      expect(ProductConfigRules.validate(catalog, c), isEmpty);
    });

    test('offers no optional module nor add-on', () {
      final plan = catalog.plan('basic')!;
      expect(ProductConfigRules.optionalModules(catalog, plan, addons: false), isEmpty);
      expect(ProductConfigRules.optionalModules(catalog, plan, addons: true), isEmpty);
    });

    test('rejects a variant or an add-on', () {
      final base = ProductConfigRules.initial(catalog, 'basic');
      expect(
        ProductConfigRules.validate(catalog, base.copyWith(variants: ['A'])).map((i) => i.type),
        contains(ConfigIssueType.variantInvalid),
      );
      final withAddon = base.copyWith(addons: [const ModuleSelection(code: 'paye')]);
      expect(ProductConfigRules.validate(catalog, withAddon), isNotEmpty);
    });
  });

  group('Standard A / B', () {
    for (final v in ['A', 'B']) {
      test('variant $v auto-selects achat + vente in standard level for $v', () {
        final c = ProductConfigRules.setVariants(catalog, standard('A'), [v]);
        expect(c.variants, [v]);
        expect(codes(c.modules), ['achat', 'vente']);
        expect(c.modules.every((m) => m.variants.length == 1 && m.variants.first == v), isTrue);
        expect(ProductConfigRules.validate(catalog, c), isEmpty);
      });
    }

    test('a single variant only: choosing B replaces A', () {
      final c = ProductConfigRules.setVariants(catalog, standard('A'), ['A', 'B']);
      expect(c.variants, hasLength(1));
    });

    test('stock and tresorerie can be taken together, alone, or not at all (high level)', () {
      var c = standard('A');
      c = ProductConfigRules.toggle(catalog, c, 'stock', selected: true);
      expect(codes(c.modules), ['achat', 'vente', 'stock']);
      expect(c.selection('stock')!.level, 'high');

      c = ProductConfigRules.toggle(catalog, c, 'tresorerie', selected: true);
      expect(codes(c.modules), ['achat', 'vente', 'tresorerie', 'stock']);

      c = ProductConfigRules.toggle(catalog, c, 'stock', selected: false);
      expect(codes(c.modules), ['achat', 'vente', 'tresorerie']);
      expect(ProductConfigRules.validate(catalog, c), isEmpty);
    });

    test('required modules cannot be removed', () {
      final c = ProductConfigRules.toggle(catalog, standard('B'), 'achat', selected: false);
      expect(c.has('achat'), isTrue);
    });

    test('changing the variant propagates to the optional modules', () {
      var c = ProductConfigRules.toggle(catalog, standard('A'), 'stock', selected: true);
      c = ProductConfigRules.setVariants(catalog, c, ['B']);
      expect(c.selection('stock')!.variants, ['B']);
    });

    test('paye is an independent add-on without variant', () {
      final c = ProductConfigRules.toggle(catalog, standard('A'), 'paye', selected: true);
      expect(c.addons.single.code, 'paye');
      expect(c.addons.single.variants, isEmpty);
    });

    test('production KIT and EN are mutually exclusive', () {
      var c = ProductConfigRules.toggle(catalog, standard('A'), 'production_kit', selected: true);
      List<ModuleSelection>? replaced;
      c = ProductConfigRules.toggle(
        catalog,
        c,
        'production_en',
        selected: true,
        onReplaced: (r) => replaced = r,
      );
      expect(codes(c.addons), ['production_en']);
      expect(codes(replaced!), ['production_kit']);

      final both = c.copyWith(addons: [
        const ModuleSelection(code: 'production_kit'),
        const ModuleSelection(code: 'production_en'),
      ]);
      expect(
        ProductConfigRules.validate(catalog, both).map((i) => i.type),
        contains(ConfigIssueType.exclusiveGroup),
      );
    });

    test('importation inherits the Standard variant (A or B)', () {
      for (final v in ['A', 'B']) {
        var c = ProductConfigRules.toggle(catalog, standard(v), 'importation', selected: true);
        expect(c.selection('importation')!.variants, [v]);
        final other = v == 'A' ? 'B' : 'A';
        c = ProductConfigRules.setVariants(catalog, c, [other]);
        expect(c.selection('importation')!.variants, [other]);
        expect(ProductConfigRules.validate(catalog, c), isEmpty);
      }
    });

    test('rejects a missing variant, a wrong level and an overridden inherited variant', () {
      final noVariant = ProductConfigRules.initial(catalog, 'standard').copyWith(variants: const []);
      expect(
        ProductConfigRules.validate(catalog, noVariant).map((i) => i.type),
        contains(ConfigIssueType.variantRequired),
      );

      var c = ProductConfigRules.toggle(catalog, standard('A'), 'stock', selected: true);
      c = ProductConfigRules.setLevel(catalog, c, 'stock', 'low'); // not allowed for stock in Standard
      expect(c.selection('stock')!.level, 'high'); // normalised back to the only allowed level

      var imp = ProductConfigRules.toggle(catalog, standard('A'), 'importation', selected: true);
      imp = imp.copyWith(addons: [imp.selection('importation')!.copyWith(variants: ['B'])]);
      expect(
        ProductConfigRules.validate(catalog, imp).map((i) => i.type),
        contains(ConfigIssueType.variantInvalid),
      );
    });
  });

  group('Full', () {
    test('takes A and B together, every core module in high mode', () {
      final c = ProductConfigRules.initial(catalog, 'full');
      expect(c.variants, ['A', 'B']);
      expect(codes(c.modules), ['achat', 'vente', 'tresorerie', 'stock']);
      expect(c.modules.map((m) => m.level).toSet(), {'high'});
      expect(c.modules.every((m) => m.variants.length == 2), isTrue);
      expect(ProductConfigRules.validate(catalog, c), isEmpty);
      expect(ProductConfigRules.selectableVariants(catalog.plan('full')!), isEmpty);
    });

    test('allows every add-on, including KIT and EN together; importation gets A + B', () {
      var c = ProductConfigRules.initial(catalog, 'full');
      for (final a in ['production_kit', 'production_en', 'importation', 'paye']) {
        c = ProductConfigRules.toggle(catalog, c, a, selected: true);
      }
      expect(codes(c.addons), ['paye', 'production_kit', 'production_en', 'importation']);
      expect(c.selection('importation')!.variants, ['A', 'B']);
      expect(ProductConfigRules.validate(catalog, c), isEmpty);
    });

    test('rejects a partial variant selection', () {
      final c = ProductConfigRules.initial(catalog, 'full').copyWith(variants: ['A']);
      expect(ProductConfigRules.validate(catalog, c), isNotEmpty);
    });
  });

  group('misc', () {
    test('no / unknown plan is invalid', () {
      expect(
        ProductConfigRules.validate(catalog, null).single.type,
        ConfigIssueType.planRequired,
      );
      expect(
        ProductConfigRules.validate(catalog, const ProductConfiguration(plan: 'gold')).single.type,
        ConfigIssueType.planUnknown,
      );
    });

    test('payload lists only selected products that have a configuration', () {
      final cfg = ProductConfigRules.initial(catalog, 'basic');
      final payload = ProductConfigRules.payload({9: cfg, 4: cfg}, [9, 5]);
      expect(payload, hasLength(1));
      expect(payload.single['product_id'], 9);
      expect((payload.single['configuration'] as Map)['plan'], 'basic');
    });

    test('equal configurations compare equal (used to detect edits)', () {
      expect(
        ProductConfigRules.initial(catalog, 'full'),
        ProductConfigRules.initial(catalog, 'full'),
      );
      expect(
        ProductConfigRules.initial(catalog, 'basic') == ProductConfigRules.initial(catalog, 'full'),
        isFalse,
      );
    });
  });
}
