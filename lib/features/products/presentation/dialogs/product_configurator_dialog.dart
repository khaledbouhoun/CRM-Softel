import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../../app/l10n/l10n.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/animated_entrance.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../data/models/product.dart';
import '../../data/models/product_configurator.dart';
import '../../domain/product_config_rules.dart';

/// Opens the configurator for [product]; resolves with the chosen
/// configuration, or `null` when cancelled.
Future<ProductConfiguration?> showProductConfiguratorDialog(
  Product product, {
  ProductConfiguration? initial,
}) => showAppDialog<ProductConfiguration>(
  ProductConfiguratorDialog(product: product, initial: initial),
);

/// Lets staff pick Plan, Variant (A/B), optional modules (with their level)
/// and add-ons of a configurable product. All rules (required modules,
/// exclusive groups, inherited variants, multi-variant plans) come from the
/// product's plans via [ProductConfigRules].
class ProductConfiguratorDialog extends StatefulWidget {
  const ProductConfiguratorDialog({
    super.key,
    required this.product,
    this.initial,
    this.onApply,
  });

  final Product product;
  final ProductConfiguration? initial;

  /// Test hook / custom handling; defaults to closing the dialog with the result.
  final void Function(ProductConfiguration configuration)? onApply;

  @override
  State<ProductConfiguratorDialog> createState() =>
      _ProductConfiguratorDialogState();
}

class _ProductConfiguratorDialogState extends State<ProductConfiguratorDialog> {
  late ProductConfigurator _catalog;
  ProductConfiguration? _config;

  @override
  void initState() {
    super.initState();
    _catalog = widget.product.configurator;
    final initial = widget.initial;
    if (initial != null && _catalog.plan(initial.plan) != null) {
      _config = ProductConfigRules.normalize(_catalog, initial);
    } else if (_catalog.activePlans.length == 1) {
      _config = ProductConfigRules.initial(
        _catalog,
        _catalog.activePlans.first.code,
      );
    }
  }

  ProductPlan? get _plan => _catalog.plan(_config?.plan);

  void _update(ProductConfiguration next) => setState(() => _config = next);

  void _apply() {
    final config = _config;
    if (config == null || !ProductConfigRules.isValid(_catalog, config)) return;
    if (widget.onApply != null) {
      widget.onApply!(config);
    } else {
      Get.back(result: config);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final plan = _plan;
    final issues = ProductConfigRules.validate(_catalog, _config);
    return FormDialog(
      title: '${tr.cfgTitle} · ${widget.product.name}',
      icon: HugeIcons.strokeRoundedPackageOpen,
      submitLabel: tr.cfgApply,
      submitEnabled: _config != null && issues.isEmpty,
      onCancel: () => Get.back(),
      onSubmit: _apply,
      width: 620,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FormSectionLabel(tr.cfgPlan),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in _catalog.activePlans)
                ChoiceChip(
                  key: ValueKey('cfg-plan-${p.code}'),
                  label: Text(p.label(locale)),
                  selected: _config?.plan == p.code,
                  onSelected: (_) =>
                      _update(ProductConfigRules.initial(_catalog, p.code)),
                ),
            ],
          ),
          if (plan == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(tr.cfgChoosePlan, style: context.text.bodySmall),
            )
          else ...[
            ..._variantSection(plan),
            ..._modulesSection(plan, locale, addons: false),
            ..._modulesSection(plan, locale, addons: true),
          ],
        ],
      ),
    );
  }

  List<Widget> _variantSection(ProductPlan plan) {
    final config = _config!;
    if (plan.variantMode == PlanVariantMode.none) return const [];
    final text = context.text;
    final header = FormSectionLabel(tr.cfgVariant);
    if (plan.variantMode == PlanVariantMode.all) {
      return [
        const SizedBox(height: 14),
        header,
        Text(
          '${tr.cfgAllVariants}: ${plan.allowedVariants.join(' + ')}',
          style: text.bodyMedium,
        ),
      ];
    }
    final multiple = plan.variantMode == PlanVariantMode.multiple;
    return [
      const SizedBox(height: 14),
      header,
      Wrap(
        spacing: 8,
        children: [
          for (final v in ProductConfigRules.selectableVariants(plan))
            ChoiceChip(
              key: ValueKey('cfg-variant-$v'),
              label: Text(v),
              selected: config.variants.contains(v),
              onSelected: (on) {
                final next = multiple
                    ? [
                        for (final x in plan.allowedVariants)
                          if (x == v ? on : config.variants.contains(x)) x,
                      ]
                    : [v];
                _update(ProductConfigRules.setVariants(_catalog, config, next));
              },
            ),
        ],
      ),
      if (config.variants.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            tr.cfgChooseVariant,
            style: text.bodySmall?.copyWith(color: context.colors.error),
          ),
        ),
    ];
  }

  List<Widget> _modulesSection(
    ProductPlan plan,
    String locale, {
    required bool addons,
  }) {
    final config = _config!;
    final required = addons
        ? const <ProductModule>[]
        : ProductConfigRules.requiredModules(_catalog, plan);
    final optional = ProductConfigRules.optionalModules(
      _catalog,
      plan,
      addons: addons,
    );
    if (required.isEmpty && optional.isEmpty) return const [];

    Widget row(ProductModule module, {required bool locked}) {
      final rule = plan.rule(module.code)!;
      final selection = config.selection(module.code);
      final on = selection != null;
      final levels = ProductConfigRules.levelsFor(module, rule);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(
              child: CheckboxListTile(
                key: ValueKey('cfg-module-${module.code}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: on,
                onChanged: locked
                    ? null
                    : (v) => _update(
                        ProductConfigRules.toggle(
                          _catalog,
                          config,
                          module.code,
                          selected: v ?? false,
                          onReplaced: (replaced) => AppFeedback.warning(
                            tr.cfgExclusiveError(module.exclusiveGroup ?? ''),
                          ),
                        ),
                      ),
                title: Text(module.label(locale)),
                subtitle: _subtitle(module, selection, locked),
              ),
            ),
            if (on && levels.length > 1)
              DropdownButton<String>(
                key: ValueKey('cfg-level-${module.code}'),
                value: selection.level,
                underline: const SizedBox.shrink(),
                items: [
                  for (final l in levels)
                    DropdownMenuItem(value: l, child: Text(l)),
                ],
                onChanged: (l) {
                  if (l != null) {
                    _update(
                      ProductConfigRules.setLevel(
                        _catalog,
                        config,
                        module.code,
                        l,
                      ),
                    );
                  }
                },
              )
            else if (on && selection.level != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Text(selection.level!, style: context.text.labelMedium),
              ),
          ],
        ),
      );
    }

    return [
      const SizedBox(height: 14),
      FormSectionLabel(addons ? tr.cfgAddons : tr.cfgModules),
      for (final m in required) row(m, locked: true),
      for (final m in optional) row(m, locked: false),
    ];
  }

  Widget? _subtitle(
    ProductModule module,
    ModuleSelection? selection,
    bool locked,
  ) {
    final parts = <String>[
      if (locked) tr.cfgIncluded,
      if (module.inheritPlanVariant) tr.cfgInheritsVariant,
      if (module.exclusiveGroup != null) tr.cfgExclusiveGroup,
      if (selection != null && selection.variants.isNotEmpty)
        selection.variants.join('/'),
    ];
    return parts.isEmpty ? null : Text(parts.join(' · '));
  }
}
