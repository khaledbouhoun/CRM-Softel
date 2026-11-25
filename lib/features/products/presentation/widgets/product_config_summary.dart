import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';
import '../../data/models/product_configurator.dart';

/// Compact chips describing a saved configuration: plan, variant(s), modules
/// and add-ons (e.g. `Standard · A · Achat · Vente · Stock · Importation A`).
class ProductConfigSummary extends StatelessWidget {
  const ProductConfigSummary({
    super.key,
    required this.configuration,
    this.dense = true,
  });

  final ProductConfiguration configuration;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final colors = context.colors;
    final style = context.text.labelSmall;

    Widget chip(String text, Color background, {Color? foreground, Key? key}) =>
        Container(
          key: key,
          padding: EdgeInsets.symmetric(horizontal: dense ? 6 : 8, vertical: 2),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text(text, style: style?.copyWith(color: foreground)),
        );

    String withVariants(ModuleSelection s) {
      final base = s.label(locale);
      return s.variants.isEmpty ? base : '$base ${s.variants.join('/')}';
    }

    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        chip(
          configuration.planLabel(locale),
          colors.primaryContainer,
          foreground: colors.onPrimaryContainer,
          key: const ValueKey('cfg-plan'),
        ),
        for (final v in configuration.variants)
          chip(v, colors.tertiaryContainer, foreground: colors.onTertiaryContainer),
        for (final m in configuration.modules)
          chip(
            m.level == null ? m.label(locale) : '${m.label(locale)} · ${m.level}',
            colors.secondaryContainer.withValues(alpha: 0.6),
          ),
        for (final a in configuration.addons)
          chip(
            withVariants(a),
            colors.surfaceContainerHighest,
            key: ValueKey('cfg-addon-${a.code}'),
          ),
      ],
    );
  }
}
