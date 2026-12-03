import '../data/models/product_configurator.dart';

enum ConfigIssueType {
  planRequired,
  planUnknown,
  variantRequired,
  variantInvalid,
  moduleUnavailable,
  addonsNotAllowed,
  levelInvalid,
  exclusiveGroup,
}

/// A rule violation of a configuration. [subject] is the module code, or the
/// exclusive group name for [ConfigIssueType.exclusiveGroup].
class ConfigIssue {
  const ConfigIssue(this.type, [this.subject]);

  final ConfigIssueType type;
  final String? subject;

  @override
  String toString() => 'ConfigIssue($type, $subject)';
}

/// Client-side twin of the server's `ProductConfigurationService`: everything
/// is driven by the plans / modules / rules downloaded with the product, so
/// the UI applies the same rules while staff pick options (required modules
/// auto-selected, exclusive groups, `importation` inheriting the A/B variant,
/// `Full` taking every variant). The server stays the authority (`422`).
abstract final class ProductConfigRules {
  // ---- building a configuration

  /// A valid starting point for [planCode]: required modules with their
  /// default level, and a default variant (the first one for `single` /
  /// `multiple`, all of them for `all`).
  static ProductConfiguration initial(
    ProductConfigurator catalog,
    String planCode,
  ) {
    final plan = catalog.plan(planCode);
    if (plan == null) return ProductConfiguration(plan: planCode);
    final variants = switch (plan.variantMode) {
      PlanVariantMode.none => const <String>[],
      PlanVariantMode.all => List<String>.of(plan.allowedVariants),
      _ => plan.allowedVariants.isEmpty
          ? const <String>[]
          : [plan.allowedVariants.first],
    };
    return normalize(
      catalog,
      ProductConfiguration(plan: planCode, variants: variants),
    );
  }

  /// Variants the plan lets staff choose from (empty: no choice to make).
  static List<String> selectableVariants(ProductPlan plan) =>
      plan.variantMode == PlanVariantMode.none ||
          plan.variantMode == PlanVariantMode.all
      ? const []
      : plan.allowedVariants;

  /// Optional modules (or add-ons when [addons]) a plan offers, in catalog order.
  static List<ProductModule> optionalModules(
    ProductConfigurator catalog,
    ProductPlan plan, {
    required bool addons,
  }) {
    if (addons && !plan.allowAddons) return const [];
    final out = <ProductModule>[];
    for (final rule in plan.rules) {
      final module = catalog.module(rule.moduleCode);
      if (module != null && !rule.isRequired && module.isAddon == addons) {
        out.add(module);
      }
    }
    out.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return out;
  }

  static List<ProductModule> requiredModules(
    ProductConfigurator catalog,
    ProductPlan plan,
  ) {
    final out = <ProductModule>[];
    for (final rule in plan.rules) {
      final module = catalog.module(rule.moduleCode);
      if (module != null && rule.isRequired) out.add(module);
    }
    out.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return out;
  }

  /// Levels a module may take inside [plan] (empty: the module has no level).
  static List<String> levelsFor(ProductModule module, PlanModuleRule rule) =>
      rule.allowedLevels.isNotEmpty ? rule.allowedLevels : module.supportedLevels;

  /// Variants a module takes given the plan's [planVariants]. Mirrors the server.
  static List<String> moduleVariants(
    ProductModule module,
    List<String> planVariants,
  ) {
    if (planVariants.isEmpty) return const [];
    final supported = module.supportedVariants;
    if (module.inheritPlanVariant) {
      return supported == null
          ? List.of(planVariants)
          : [for (final v in planVariants) if (supported.contains(v)) v];
    }
    return supported == null
        ? const []
        : [for (final v in planVariants) if (supported.contains(v)) v];
  }

  // ---- editing

  /// Adds required modules, fills levels and inherited variants, drops
  /// anything the plan does not offer and orders entries like the catalog.
  static ProductConfiguration normalize(
    ProductConfigurator catalog,
    ProductConfiguration config,
  ) {
    final plan = catalog.plan(config.plan);
    if (plan == null) return config;

    ModuleSelection? build(PlanModuleRule rule, ModuleSelection? given) {
      final module = catalog.module(rule.moduleCode);
      if (module == null) return null;
      final levels = levelsFor(module, rule);
      String? level = given?.level;
      if (!levels.contains(level)) {
        level = rule.defaultLevel ?? (levels.length == 1 ? levels.first : null);
      }
      if (levels.isEmpty) level = null;
      return ModuleSelection(
        code: module.code,
        level: level,
        variants: moduleVariants(module, config.variants),
        name: module.name,
        nameI18n: module.nameI18n,
      );
    }

    final modules = <ModuleSelection>[];
    final addons = <ModuleSelection>[];
    for (final rule in plan.rules) {
      final module = catalog.module(rule.moduleCode);
      if (module == null) continue;
      final given = config.selection(rule.moduleCode);
      final wanted = rule.isRequired || given != null;
      if (!wanted) continue;
      if (module.isAddon && !plan.allowAddons) continue;
      final entry = build(rule, given);
      if (entry == null) continue;
      (module.isAddon ? addons : modules).add(entry);
    }

    int order(ModuleSelection s) => catalog.module(s.code)?.sortOrder ?? 0;
    modules.sort((a, b) => order(a).compareTo(order(b)));
    addons.sort((a, b) => order(a).compareTo(order(b)));
    return ProductConfiguration(
      plan: config.plan,
      planName: plan.name,
      planNameI18n: plan.nameI18n,
      variants: config.variants,
      modules: modules,
      addons: addons,
    );
  }

  /// Chooses the variant(s) of a `single` / `multiple` plan and propagates it
  /// to every variant-aware module (and to inheriting add-ons).
  static ProductConfiguration setVariants(
    ProductConfigurator catalog,
    ProductConfiguration config,
    List<String> variants,
  ) {
    final plan = catalog.plan(config.plan);
    if (plan == null) return config;
    final allowed = plan.allowedVariants;
    var next = [for (final v in variants) if (allowed.contains(v)) v];
    if (plan.variantMode == PlanVariantMode.single && next.length > 1) {
      next = [next.last];
    }
    return normalize(catalog, config.copyWith(variants: next));
  }

  /// Checks / unchecks an optional module or add-on. Required modules cannot
  /// be removed. Checking a member of an exclusive group (when the plan
  /// enforces groups) unchecks its siblings; they are reported in [onReplaced].
  static ProductConfiguration toggle(
    ProductConfigurator catalog,
    ProductConfiguration config,
    String code, {
    required bool selected,
    void Function(List<ModuleSelection> replaced)? onReplaced,
  }) {
    final plan = catalog.plan(config.plan);
    final module = catalog.module(code);
    final rule = plan?.rule(code);
    if (plan == null || module == null || rule == null) return config;
    if (rule.isRequired) return config;

    final modules = [...config.modules];
    final addons = [...config.addons];
    List<ModuleSelection> target() => module.isAddon ? addons : modules;

    if (!selected) {
      target().removeWhere((s) => s.code == code);
      return normalize(
        catalog,
        config.copyWith(modules: modules, addons: addons),
      );
    }

    if (module.isAddon && !plan.allowAddons) return config;

    final replaced = <ModuleSelection>[];
    final group = module.exclusiveGroup;
    if (group != null && plan.enforceExclusiveGroups) {
      bool sameGroup(ModuleSelection s) =>
          s.code != code && catalog.module(s.code)?.exclusiveGroup == group;
      replaced
        ..addAll(modules.where(sameGroup))
        ..addAll(addons.where(sameGroup));
      modules.removeWhere(sameGroup);
      addons.removeWhere(sameGroup);
    }
    if (!target().any((s) => s.code == code)) {
      target().add(ModuleSelection(code: code));
    }
    if (replaced.isNotEmpty) onReplaced?.call(replaced);
    return normalize(
      catalog,
      config.copyWith(modules: modules, addons: addons),
    );
  }

  /// Sets the level (`low` / `standard` / `high`) of a selected module.
  static ProductConfiguration setLevel(
    ProductConfigurator catalog,
    ProductConfiguration config,
    String code,
    String level,
  ) {
    ModuleSelection apply(ModuleSelection s) =>
        s.code == code ? s.copyWith(level: level) : s;
    return normalize(
      catalog,
      config.copyWith(
        modules: [for (final m in config.modules) apply(m)],
        addons: [for (final a in config.addons) apply(a)],
      ),
    );
  }

  // ---- validation

  /// Every violation of [config] (empty list: valid). Same checks as the server.
  static List<ConfigIssue> validate(
    ProductConfigurator catalog,
    ProductConfiguration? config,
  ) {
    if (config == null || config.plan.isEmpty) {
      return const [ConfigIssue(ConfigIssueType.planRequired)];
    }
    final plan = catalog.plan(config.plan);
    if (plan == null || !plan.isActive) {
      return [ConfigIssue(ConfigIssueType.planUnknown, config.plan)];
    }

    final issues = <ConfigIssue>[];
    final allowed = plan.allowedVariants;
    final v = config.variants;
    switch (plan.variantMode) {
      case PlanVariantMode.none:
        if (v.isNotEmpty) {
          issues.add(const ConfigIssue(ConfigIssueType.variantInvalid));
        }
      case PlanVariantMode.all:
        if (v.length != allowed.length || !allowed.every(v.contains)) {
          issues.add(const ConfigIssue(ConfigIssueType.variantInvalid));
        }
      case PlanVariantMode.single:
      case PlanVariantMode.multiple:
        if (v.isEmpty) {
          issues.add(const ConfigIssue(ConfigIssueType.variantRequired));
        } else if (!v.every(allowed.contains) ||
            (plan.variantMode == PlanVariantMode.single && v.length > 1)) {
          issues.add(const ConfigIssue(ConfigIssueType.variantInvalid));
        }
    }

    final seen = <String>{};
    final groups = <String, List<String>>{};
    for (final s in [...config.modules, ...config.addons]) {
      final rule = plan.rule(s.code);
      final module = catalog.module(s.code);
      if (rule == null || module == null || !seen.add(s.code)) {
        issues.add(ConfigIssue(ConfigIssueType.moduleUnavailable, s.code));
        continue;
      }
      if (module.isAddon && !plan.allowAddons) {
        issues.add(ConfigIssue(ConfigIssueType.addonsNotAllowed, s.code));
      }
      final levels = levelsFor(module, rule);
      if (levels.isEmpty ? s.level != null : !levels.contains(s.level)) {
        issues.add(ConfigIssue(ConfigIssueType.levelInvalid, s.code));
      }
      final expected = [...moduleVariants(module, v)]..sort();
      final actual = [...s.variants]..sort();
      if (expected.join(',') != actual.join(',')) {
        issues.add(ConfigIssue(ConfigIssueType.variantInvalid, s.code));
      }
      final group = module.exclusiveGroup;
      if (group != null) (groups[group] ??= []).add(s.code);
    }

    for (final rule in plan.rules) {
      if (rule.isRequired && !seen.contains(rule.moduleCode)) {
        issues.add(ConfigIssue(ConfigIssueType.moduleUnavailable, rule.moduleCode));
      }
    }
    if (plan.enforceExclusiveGroups) {
      for (final e in groups.entries) {
        if (e.value.length > 1) {
          issues.add(ConfigIssue(ConfigIssueType.exclusiveGroup, e.key));
        }
      }
    }
    return issues;
  }

  /// `product_configurations` body: one `{product_id, configuration}` per
  /// selected product that has a configuration.
  static List<Map<String, dynamic>> payload(
    Map<int, ProductConfiguration> configurations,
    Iterable<int> productIds,
  ) => [
    for (final id in productIds)
      if (configurations[id] != null)
        {'product_id': id, 'configuration': configurations[id]!.toJson()},
  ];

  static bool isValid(ProductConfigurator catalog, ProductConfiguration? c) =>
      validate(catalog, c).isEmpty;
}
