import 'package:softel_crm/features/products/data/models/product.dart';
import 'package:softel_crm/features/products/data/models/product_configurator.dart';

/// GestCom configurator exactly as `GET /products/{id}` returns it
/// (`configurator` block, same data as the server's GestComConfiguratorSeeder).
Map<String, dynamic> gestcomConfiguratorJson() {
  Map<String, dynamic> core(String code) => {
    'code': code,
    'name': code,
    'is_addon': false,
    'supported_levels': ['low', 'standard', 'high'],
    'supported_variants': ['A', 'B'],
    'sort_order': ['achat', 'vente', 'tresorerie', 'stock'].indexOf(code),
  };
  Map<String, dynamic> addon(String code, int order, {String? group}) => {
    'code': code,
    'name': code,
    'is_addon': true,
    'supported_levels': <String>[],
    'supported_variants': code == 'importation' ? ['A', 'B'] : null,
    'exclusive_group': group,
    'inherit_plan_variant': code == 'importation',
    'sort_order': order,
  };
  Map<String, dynamic> required(String code, String level) => {
    'module_code': code,
    'is_required': true,
    'is_optional': false,
    'allowed_levels': [level],
    'default_level': level,
  };
  Map<String, dynamic> optional(String code, [String? level]) => {
    'module_code': code,
    'is_required': false,
    'is_optional': true,
    'allowed_levels': level == null ? <String>[] : [level],
    'default_level': level,
  };
  final addons = [
    optional('paye'),
    optional('production_kit'),
    optional('production_en'),
    optional('importation'),
  ];

  return {
    'has_plans': true,
    'modules': [
      core('achat'),
      core('vente'),
      core('tresorerie'),
      core('stock'),
      addon('paye', 4),
      addon('production_kit', 5, group: 'production'),
      addon('production_en', 6, group: 'production'),
      addon('importation', 7),
    ],
    'plans': [
      {
        'code': 'basic',
        'name': 'Basic',
        'variant_mode': 'none',
        'allowed_variants': <String>[],
        'allow_addons': false,
        'enforce_exclusive_groups': true,
        'is_active': true,
        'rules': [
          for (final c in ['achat', 'vente', 'tresorerie', 'stock'])
            required(c, 'low'),
        ],
      },
      {
        'code': 'standard',
        'name': 'Standard',
        'variant_mode': 'single',
        'allowed_variants': ['A', 'B'],
        'allow_addons': true,
        'enforce_exclusive_groups': true,
        'is_active': true,
        'rules': [
          required('achat', 'standard'),
          required('vente', 'standard'),
          optional('stock', 'high'),
          optional('tresorerie', 'high'),
          ...addons,
        ],
      },
      {
        'code': 'full',
        'name': 'Full',
        'variant_mode': 'all',
        'allowed_variants': ['A', 'B'],
        'allow_addons': true,
        'enforce_exclusive_groups': false,
        'is_active': true,
        'rules': [
          for (final c in ['achat', 'vente', 'tresorerie', 'stock'])
            required(c, 'high'),
          ...addons,
        ],
      },
    ],
  };
}

ProductConfigurator gestcomConfigurator() =>
    ProductConfigurator.fromJson(gestcomConfiguratorJson());

Product gestcomProduct({int id = 9}) => Product.fromJson({
  'id': id,
  'name': 'GestCom',
  'is_active': true,
  'configurator': gestcomConfiguratorJson(),
});
