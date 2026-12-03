import '../../../../core/utils/json_utils.dart';

/// How many variants (A / B...) a plan accepts.
enum PlanVariantMode {
  /// No variants at all (e.g. Basic).
  none,

  /// Exactly one of the allowed variants (e.g. Standard A *or* B).
  single,

  /// Any non-empty subset of the allowed variants.
  multiple,

  /// Every allowed variant together (e.g. Full A *and* B).
  all;

  static PlanVariantMode fromCode(String? code) => values.firstWhere(
    (m) => m.name == code,
    orElse: () => PlanVariantMode.none,
  );
}

String _localized(Map<String, String>? i18n, String fallback, String? locale) {
  if (i18n == null || i18n.isEmpty) return fallback;
  return i18n[locale] ?? (fallback.isNotEmpty ? fallback : i18n['en']) ?? '';
}

Map<String, String>? _i18nMap(Object? value) {
  if (value is! Map) return null;
  final out = <String, String>{
    for (final e in value.entries)
      if (e.value != null && e.value.toString().trim().isNotEmpty)
        e.key.toString(): e.value.toString(),
  };
  return out.isEmpty ? null : out;
}

List<String> _strings(Object? value) => value is List
    ? [
        for (final e in value)
          if (e != null) e.toString(),
      ]
    : const [];

List<String>? _stringsOrNull(Object? value) =>
    value is List ? _strings(value) : null;

/// A module (achat, stock...) or an add-on/extension (paye, production_kit...).
class ProductModule {
  const ProductModule({
    required this.code,
    required this.name,
    this.id,
    this.nameI18n,
    this.isAddon = false,
    this.supportedLevels = const [],
    this.supportedVariants,
    this.exclusiveGroup,
    this.inheritPlanVariant = false,
    this.sortOrder = 0,
    this.linkedProductId,
    this.linkedProductName,
  });

  final int? id;
  final String code;
  final String name;
  final Map<String, String>? nameI18n;
  final bool isAddon;
  final List<String> supportedLevels;

  /// `null`: the module has no variant dimension.
  final List<String>? supportedVariants;

  /// Members of one group are mutually exclusive (production_kit / production_en).
  final String? exclusiveGroup;

  /// Automatically takes the variant(s) of the plan (e.g. Importation A/B).
  final bool inheritPlanVariant;
  final int sortOrder;

  /// Standalone product this module stands for (e.g. Paye inside GestCom):
  /// the product is still sold alone, the plan rules govern it as an add-on.
  final int? linkedProductId;
  final String? linkedProductName;

  ProductModule withLinkedProduct(int? productId, {String? name}) =>
      ProductModule(
        id: id,
        code: code,
        name: this.name,
        nameI18n: nameI18n,
        isAddon: isAddon,
        supportedLevels: supportedLevels,
        supportedVariants: supportedVariants,
        exclusiveGroup: exclusiveGroup,
        inheritPlanVariant: inheritPlanVariant,
        sortOrder: sortOrder,
        linkedProductId: productId,
        linkedProductName: productId == null ? null : name,
      );

  String label([String? locale]) => _localized(nameI18n, name, locale);

  factory ProductModule.fromJson(JsonMap json) => ProductModule(
    id: asIntOrNull(json['id']),
    code: asString(json['code']),
    name: asString(json['name']),
    nameI18n: _i18nMap(json['name_i18n']),
    isAddon: asBool(json['is_addon']),
    supportedLevels: _strings(json['supported_levels']),
    supportedVariants: _stringsOrNull(json['supported_variants']),
    exclusiveGroup: asStringOrNull(json['exclusive_group']),
    inheritPlanVariant: asBool(json['inherit_plan_variant']),
    sortOrder: asInt(json['sort_order']),
    linkedProductId: asIntOrNull(json['linked_product_id']),
    linkedProductName: asStringOrNull(
      asMapOrNull(json['linked_product'])?['name'],
    ),
  );

  JsonMap toJson() => {
    'code': code,
    'name': name,
    if (nameI18n != null) 'name_i18n': nameI18n,
    'is_addon': isAddon,
    'supported_levels': supportedLevels.isEmpty ? null : supportedLevels,
    'supported_variants': supportedVariants,
    'exclusive_group': exclusiveGroup,
    'inherit_plan_variant': inheritPlanVariant,
    'sort_order': sortOrder,
    'linked_product_id': linkedProductId,
  };
}

/// How a module behaves inside one plan.
class PlanModuleRule {
  const PlanModuleRule({
    required this.moduleCode,
    this.isRequired = false,
    this.isOptional = false,
    this.allowedLevels = const [],
    this.defaultLevel,
  });

  final String moduleCode;
  final bool isRequired;
  final bool isOptional;
  final List<String> allowedLevels;
  final String? defaultLevel;

  PlanModuleRule copyWith({
    bool? isRequired,
    bool? isOptional,
    String? defaultLevel,
  }) => PlanModuleRule(
    moduleCode: moduleCode,
    isRequired: isRequired ?? this.isRequired,
    isOptional: isOptional ?? this.isOptional,
    allowedLevels: allowedLevels,
    defaultLevel: defaultLevel ?? this.defaultLevel,
  );

  factory PlanModuleRule.fromJson(JsonMap json) => PlanModuleRule(
    moduleCode: asString(json['module_code']),
    isRequired: asBool(json['is_required']),
    isOptional: asBool(json['is_optional']),
    allowedLevels: _strings(json['allowed_levels']),
    defaultLevel: asStringOrNull(json['default_level']),
  );

  JsonMap toJson() => {
    'module_code': moduleCode,
    'is_required': isRequired,
    'is_optional': isOptional,
    'allowed_levels': allowedLevels.isEmpty ? null : allowedLevels,
    'default_level': defaultLevel,
  };
}

/// A tier of a product (Basic / Standard / Full...).
class ProductPlan {
  const ProductPlan({
    required this.code,
    required this.name,
    this.id,
    this.nameI18n,
    this.description,
    this.variantMode = PlanVariantMode.none,
    this.allowedVariants = const [],
    this.allowAddons = true,
    this.enforceExclusiveGroups = true,
    this.isActive = true,
    this.sortOrder = 0,
    this.rules = const [],
  });

  final int? id;
  final String code;
  final String name;
  final Map<String, String>? nameI18n;
  final String? description;
  final PlanVariantMode variantMode;
  final List<String> allowedVariants;
  final bool allowAddons;
  final bool enforceExclusiveGroups;
  final bool isActive;
  final int sortOrder;
  final List<PlanModuleRule> rules;

  String label([String? locale]) => _localized(nameI18n, name, locale);

  PlanModuleRule? rule(String moduleCode) {
    for (final r in rules) {
      if (r.moduleCode == moduleCode) return r;
    }
    return null;
  }

  ProductPlan copyWith({
    String? name,
    PlanVariantMode? variantMode,
    List<String>? allowedVariants,
    bool? allowAddons,
    bool? enforceExclusiveGroups,
    bool? isActive,
    List<PlanModuleRule>? rules,
  }) => ProductPlan(
    id: id,
    code: code,
    name: name ?? this.name,
    nameI18n: name == null ? nameI18n : null,
    description: description,
    variantMode: variantMode ?? this.variantMode,
    allowedVariants: allowedVariants ?? this.allowedVariants,
    allowAddons: allowAddons ?? this.allowAddons,
    enforceExclusiveGroups:
        enforceExclusiveGroups ?? this.enforceExclusiveGroups,
    isActive: isActive ?? this.isActive,
    sortOrder: sortOrder,
    rules: rules ?? this.rules,
  );

  factory ProductPlan.fromJson(JsonMap json) => ProductPlan(
    id: asIntOrNull(json['id']),
    code: asString(json['code']),
    name: asString(json['name']),
    nameI18n: _i18nMap(json['name_i18n']),
    description: asStringOrNull(json['description']),
    variantMode: PlanVariantMode.fromCode(asStringOrNull(json['variant_mode'])),
    allowedVariants: _strings(json['allowed_variants']),
    allowAddons: asBool(json['allow_addons'], fallback: true),
    enforceExclusiveGroups: asBool(
      json['enforce_exclusive_groups'],
      fallback: true,
    ),
    isActive: asBool(json['is_active'], fallback: true),
    sortOrder: asInt(json['sort_order']),
    rules: asList(json['rules'], PlanModuleRule.fromJson),
  );

  JsonMap toJson() => {
    'code': code,
    'name': name,
    if (nameI18n != null) 'name_i18n': nameI18n,
    'description': description,
    'variant_mode': variantMode.name,
    'allowed_variants': allowedVariants.isEmpty ? null : allowedVariants,
    'allow_addons': allowAddons,
    'enforce_exclusive_groups': enforceExclusiveGroups,
    'is_active': isActive,
    'sort_order': sortOrder,
    'rules': [for (final r in rules) r.toJson()],
  };
}

/// The whole parameter set of a product: its modules / add-ons and its plans.
class ProductConfigurator {
  const ProductConfigurator({
    this.modules = const [],
    this.plans = const [],
    this.hasPlans = false,
  });

  static const empty = ProductConfigurator();

  final List<ProductModule> modules;
  final List<ProductPlan> plans;
  final bool hasPlans;

  List<ProductPlan> get activePlans => [
    for (final p in plans)
      if (p.isActive) p,
  ];

  ProductModule? module(String code) {
    for (final m in modules) {
      if (m.code == code) return m;
    }
    return null;
  }

  ProductPlan? plan(String? code) {
    for (final p in plans) {
      if (p.code == code) return p;
    }
    return null;
  }

  ProductConfigurator copyWith({
    List<ProductModule>? modules,
    List<ProductPlan>? plans,
  }) {
    final nextPlans = plans ?? this.plans;
    return ProductConfigurator(
      modules: modules ?? this.modules,
      plans: nextPlans,
      hasPlans: nextPlans.any((p) => p.isActive),
    );
  }

  factory ProductConfigurator.fromJson(JsonMap json) {
    final plans = asList(json['plans'], ProductPlan.fromJson);
    return ProductConfigurator(
      modules: asList(json['modules'], ProductModule.fromJson),
      plans: plans,
      hasPlans: json.containsKey('has_plans')
          ? asBool(json['has_plans'])
          : plans.any((p) => p.isActive),
    );
  }

  /// Body of PUT `/products/{id}/configurator`.
  JsonMap toJson() => {
    'modules': [for (final m in modules) m.toJson()],
    'plans': [for (final p in plans) p.toJson()],
  };
}

/// One selected module / add-on of a configuration.
class ModuleSelection {
  const ModuleSelection({
    required this.code,
    this.level,
    this.variants = const [],
    this.name,
    this.nameI18n,
  });

  final String code;
  final String? level;
  final List<String> variants;

  /// Display data returned by the server on saved configurations.
  final String? name;
  final Map<String, String>? nameI18n;

  String label([String? locale]) => _localized(nameI18n, name ?? code, locale);

  ModuleSelection copyWith({String? level, List<String>? variants}) =>
      ModuleSelection(
        code: code,
        level: level ?? this.level,
        variants: variants ?? this.variants,
        name: name,
        nameI18n: nameI18n,
      );

  factory ModuleSelection.fromJson(JsonMap json) => ModuleSelection(
    code: asString(json['code']),
    level: asStringOrNull(json['level']),
    variants: _strings(json['variants']),
    name: asStringOrNull(json['name']),
    nameI18n: _i18nMap(json['name_i18n']),
  );

  JsonMap toJson() => {'code': code, 'level': level, 'variants': variants};

  @override
  bool operator ==(Object other) =>
      other is ModuleSelection &&
      other.code == code &&
      other.level == level &&
      _same(other.variants, variants);

  @override
  int get hashCode => Object.hash(code, level, variants.join(','));
}

bool _same(List<String> a, List<String> b) =>
    a.length == b.length && a.toSet().containsAll(b);

/// The exact selection of a prospect / customer for a configurable product:
/// plan, variant(s), modules and add-ons. Mirrors the server's `configuration`.
class ProductConfiguration {
  const ProductConfiguration({
    required this.plan,
    this.planName,
    this.planNameI18n,
    this.variants = const [],
    this.modules = const [],
    this.addons = const [],
  });

  final String plan;
  final String? planName;
  final Map<String, String>? planNameI18n;
  final List<String> variants;
  final List<ModuleSelection> modules;
  final List<ModuleSelection> addons;

  String planLabel([String? locale]) =>
      _localized(planNameI18n, planName ?? plan, locale);

  ModuleSelection? selection(String code) {
    for (final s in [...modules, ...addons]) {
      if (s.code == code) return s;
    }
    return null;
  }

  bool has(String code) => selection(code) != null;

  ProductConfiguration copyWith({
    String? plan,
    List<String>? variants,
    List<ModuleSelection>? modules,
    List<ModuleSelection>? addons,
  }) => ProductConfiguration(
    plan: plan ?? this.plan,
    planName: plan == null ? planName : null,
    planNameI18n: plan == null ? planNameI18n : null,
    variants: variants ?? this.variants,
    modules: modules ?? this.modules,
    addons: addons ?? this.addons,
  );

  factory ProductConfiguration.fromJson(JsonMap json) => ProductConfiguration(
    plan: asString(json['plan']),
    planName: asStringOrNull(json['plan_name']),
    planNameI18n: _i18nMap(json['plan_name_i18n']),
    variants: _strings(json['variants']),
    modules: asList(json['modules'], ModuleSelection.fromJson),
    addons: asList(json['addons'], ModuleSelection.fromJson),
  );

  /// Body sent to the server (`product_configurations[].configuration`).
  JsonMap toJson() => {
    'plan': plan,
    'variants': variants,
    'modules': [for (final m in modules) m.toJson()],
    'addons': [for (final a in addons) a.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is ProductConfiguration &&
      other.plan == plan &&
      _same(other.variants, variants) &&
      _sameSel(other.modules, modules) &&
      _sameSel(other.addons, addons);

  @override
  int get hashCode =>
      Object.hash(plan, variants.join(','), modules.length, addons.length);
}

bool _sameSel(List<ModuleSelection> a, List<ModuleSelection> b) =>
    a.length == b.length && a.every(b.contains);
