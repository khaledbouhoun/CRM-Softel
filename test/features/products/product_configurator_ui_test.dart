import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:softel_crm/app/l10n/l10n.dart';
import 'package:softel_crm/app/theme/app_theme.dart';
import 'package:softel_crm/features/products/data/models/product.dart';
import 'package:softel_crm/features/products/data/models/product_configurator.dart';
import 'package:softel_crm/features/products/domain/product_config_rules.dart';
import 'package:softel_crm/features/products/presentation/dialogs/product_configurator_dialog.dart';
import 'package:softel_crm/features/products/presentation/widgets/product_config_summary.dart';
import 'package:softel_crm/features/products/presentation/widgets/product_selector.dart';

import '../../helpers/gestcom_fixture.dart';

Widget host(Widget child, {bool scroll = true}) => GetMaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: scroll ? SingleChildScrollView(child: child) : child),
);

void useDesktopSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(1600, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() => Get.testMode = true);
  tearDown(Get.reset);

  group('ProductConfiguratorDialog', () {
    testWidgets('Standard B + stock + importation + production EN', (tester) async {
      useDesktopSize(tester);
      ProductConfiguration? applied;
      await tester.pumpWidget(
        host(
          ProductConfiguratorDialog(
            product: gestcomProduct(),
            onApply: (c) => applied = c,
          ),
          scroll: false,
        ),
      );

      await tester.tap(find.byKey(const ValueKey('cfg-plan-standard')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('cfg-variant-B')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('cfg-module-stock')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('cfg-module-importation')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('cfg-module-production_kit')));
      await tester.pump();
      // KIT and EN are exclusive: choosing EN unchecks KIT.
      await tester.tap(find.byKey(const ValueKey('cfg-module-production_en')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.tap(find.text(tr.cfgApply));
      await tester.pump();

      expect(applied, isNotNull);
      expect(applied!.plan, 'standard');
      expect(applied!.variants, ['B']);
      expect(applied!.modules.map((m) => m.code), ['achat', 'vente', 'stock']);
      expect(applied!.addons.map((a) => a.code), ['production_en', 'importation']);
      expect(applied!.selection('importation')!.variants, ['B']);
      expect(ProductConfigRules.isValid(gestcomProduct().configurator, applied), isTrue);
    });

    testWidgets('Basic locks every module and hides variants and add-ons', (tester) async {
      useDesktopSize(tester);
      await tester.pumpWidget(
        host(ProductConfiguratorDialog(product: gestcomProduct(), onApply: (_) {}), scroll: false),
      );
      await tester.tap(find.byKey(const ValueKey('cfg-plan-basic')));
      await tester.pump();

      expect(find.byKey(const ValueKey('cfg-variant-A')), findsNothing);
      expect(find.byKey(const ValueKey('cfg-module-importation')), findsNothing);
      final stock = tester.widget<CheckboxListTile>(
        find.byKey(const ValueKey('cfg-module-stock')),
      );
      expect(stock.value, isTrue);
      expect(stock.onChanged, isNull);
    });

    testWidgets('Full includes both variants and cannot be edited per variant', (tester) async {
      useDesktopSize(tester);
      ProductConfiguration? applied;
      await tester.pumpWidget(
        host(ProductConfiguratorDialog(product: gestcomProduct(), onApply: (c) => applied = c), scroll: false),
      );
      await tester.tap(find.byKey(const ValueKey('cfg-plan-full')));
      await tester.pump();
      expect(find.byKey(const ValueKey('cfg-variant-A')), findsNothing);

      await tester.tap(find.text(tr.cfgApply));
      await tester.pump();
      expect(applied!.variants, ['A', 'B']);
    });

    testWidgets('Apply stays disabled until a plan is chosen', (tester) async {
      useDesktopSize(tester);
      var called = false;
      await tester.pumpWidget(
        host(ProductConfiguratorDialog(product: gestcomProduct(), onApply: (_) => called = true), scroll: false),
      );
      await tester.tap(find.text(tr.cfgApply), warnIfMissed: false);
      await tester.pump();
      expect(called, isFalse);
    });
  });

  group('ProductConfigSummary', () {
    testWidgets('shows plan, variant, modules and add-ons as chips', (tester) async {
      final catalog = gestcomConfigurator();
      var c = ProductConfigRules.initial(catalog, 'standard');
      c = ProductConfigRules.toggle(catalog, c, 'importation', selected: true);
      await tester.pumpWidget(host(ProductConfigSummary(configuration: c)));

      expect(find.byKey(const ValueKey('cfg-plan')), findsOneWidget);
      expect(find.text('Standard'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
      expect(find.byKey(const ValueKey('cfg-addon-importation')), findsOneWidget);
    });
  });

  group('ProductSelector', () {
    testWidgets('a configurable product shows its saved configuration', (tester) async {
      useDesktopSize(tester);
      final product = gestcomProduct();
      final config = ProductConfigRules.initial(product.configurator, 'full');
      await tester.pumpWidget(
        host(
          ProductSelector(
            products: [product],
            selectedIds: {product.id},
            onToggle: (_, _) {},
            configurations: {product.id: config},
            onConfigured: (_, _) {},
          ),
        ),
      );
      expect(find.byKey(ValueKey('cfg-row-${product.id}')), findsOneWidget);
      expect(find.text('Full'), findsOneWidget);
      expect(find.text(tr.cfgConfigure), findsOneWidget);
    });

    testWidgets('without a configuration it asks to configure', (tester) async {
      useDesktopSize(tester);
      final product = gestcomProduct();
      await tester.pumpWidget(
        host(
          ProductSelector(
            products: [product],
            selectedIds: {product.id},
            onToggle: (_, _) {},
            onConfigured: (_, _) {},
          ),
        ),
      );
      expect(find.text(tr.cfgNotConfigured), findsOneWidget);
    });

    testWidgets('classic products still toggle directly', (tester) async {
      useDesktopSize(tester);
      final plain = Product.fromJson({'id': 3, 'name': 'Plain'});
      int? toggled;
      await tester.pumpWidget(
        host(
          ProductSelector(
            products: [plain],
            selectedIds: const {},
            onToggle: (id, on) => toggled = on ? id : null,
            onConfigured: (_, _) {},
          ),
        ),
      );
      await tester.tap(find.text(plain.name));
      await tester.pump();
      expect(toggled, plain.id);
    });
  });
}
