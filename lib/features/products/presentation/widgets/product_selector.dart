import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../data/models/product.dart';
import '../../data/models/product_configurator.dart';
import '../../domain/pack_rules.dart';
import '../dialogs/product_configurator_dialog.dart';
import 'product_config_summary.dart';
import '../../../../app/l10n/l10n.dart';

/// Multi-select of products shown as filter chips.
///
/// Only active products can be newly selected; an inactive product already
/// associated stays visible (and can be removed).
class ProductSelector extends StatelessWidget {
  const ProductSelector({
    super.key,
    required this.products,
    required this.selectedIds,
    required this.onToggle,
    this.errorText,
    this.enabled = true,
    this.configurations = const {},
    this.onConfigured,
  });

  final List<Product> products;
  final Set<int> selectedIds;
  final void Function(int productId, bool selected) onToggle;
  final String? errorText;
  final bool enabled;

  /// Saved configuration per configurable product id. When [onConfigured] is
  /// provided, checking a product that has plans opens the configurator
  /// (cancelling leaves it unchecked) and the choice is reported through it.
  final Map<int, ProductConfiguration> configurations;
  final void Function(int productId, ProductConfiguration configuration)?
  onConfigured;

  Future<void> _configure(Product product) async {
    final result = await showProductConfiguratorDialog(
      product,
      initial: configurations[product.id],
    );
    if (result == null) return;
    if (!selectedIds.contains(product.id)) _select(product);
    onConfigured?.call(product.id, result);
  }

  void _select(Product product) {
    // One product per pack: checking a tier unchecks its siblings.
    final replaced = PackRules.siblingsToClear(
      catalog: products,
      selected: selectedIds,
      productId: product.id,
    );
    for (final sibling in replaced) {
      onToggle(sibling.id, false);
    }
    if (replaced.isNotEmpty) {
      AppFeedback.warning(
        tr.prPackReplaced(replaced.map((p) => p.name).join(', ')),
      );
    }
    onToggle(product.id, true);
  }

  @override
  Widget build(BuildContext context) {
    final visible = products
        .where((p) => p.isActive || selectedIds.contains(p.id))
        .toList();
    return InputDecorator(
      decoration: InputDecoration(
        labelText: tr.interestedProducts,
        errorText: errorText,
        helperText: tr.selectedCount(selectedIds.length),
      ),
      child: visible.isEmpty
          ? Text(tr.noActiveProducts, style: context.text.bodySmall)
          : Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final product in visible)
                  FilterChip(
                    label: Text(
                      product.isActive
                          ? product.name
                          : tr.productInactiveSuffix(product.name),
                    ),
                    selected: selectedIds.contains(product.id),
                    onSelected: !enabled
                        ? null
                        : (selected) {
                            if (selected && !product.isActive) return;
                            if (selected &&
                                product.isConfigurable &&
                                onConfigured != null) {
                              _configure(product);
                              return;
                            }
                            if (selected) {
                              _select(product);
                              return;
                            }
                            onToggle(product.id, false);
                          },
                  ),
                for (final product in visible)
                  if (onConfigured != null &&
                      product.isConfigurable &&
                      selectedIds.contains(product.id))
                    _ConfigurationRow(
                      product: product,
                      configuration: configurations[product.id],
                      enabled: enabled,
                      onConfigure: () => _configure(product),
                    ),
              ],
            ),
    );
  }
}

/// Saved configuration of one selected configurable product, with an edit button.
class _ConfigurationRow extends StatelessWidget {
  const _ConfigurationRow({
    required this.product,
    required this.configuration,
    required this.enabled,
    required this.onConfigure,
  });

  final Product product;
  final ProductConfiguration? configuration;
  final bool enabled;
  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Row(
      key: ValueKey('cfg-row-${product.id}'),
      children: [
        Text('${product.name}: ', style: context.text.labelMedium),
        Expanded(
          child: configuration == null
              ? Text(
                  tr.cfgNotConfigured,
                  style: context.text.bodySmall?.copyWith(
                    color: context.colors.error,
                  ),
                )
              : ProductConfigSummary(configuration: configuration!),
        ),
        TextButton(
          onPressed: enabled ? onConfigure : null,
          child: Text(tr.cfgConfigure),
        ),
      ],
    ),
  );
}

/// Read-only list of product chips.
class ProductChips extends StatelessWidget {
  const ProductChips({super.key, required this.products, this.max});

  final List<Product> products;
  final int? max;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return Text('—', style: context.text.bodyMedium);
    }
    final shown = max == null ? products : products.take(max!).toList();
    final rest = products.length - shown.length;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final p in shown)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: context.colors.secondaryContainer.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(p.name, style: context.text.labelSmall),
          ),
        if (rest > 0)
          Tooltip(
            message: products.skip(shown.length).map((p) => p.name).join(', '),
            child: Text('+$rest', style: context.text.labelSmall),
          ),
      ],
    );
  }
}
