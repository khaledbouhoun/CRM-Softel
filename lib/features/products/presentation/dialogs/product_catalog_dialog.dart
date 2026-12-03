import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../../app/l10n/l10n.dart';
import '../../../../app/services/lookup_service.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/widgets/animated_entrance.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../data/models/product.dart';
import '../../data/models/product_configurator.dart';
import '../../domain/products_repository.dart';

/// Admin view of a product's plans, modules and rules (what each plan
/// includes, what is optional, which add-ons it allows). Staff can edit the
/// flags of each plan, set every module to *not in plan / optional /
/// required*, and add plans or modules; the whole schema is saved at once.
Future<void> showProductCatalogDialog(Product product) =>
    showAppDialog<void>(ProductCatalogDialog(product: product));

class ProductCatalogDialog extends StatefulWidget {
  const ProductCatalogDialog({
    super.key,
    required this.product,
    this.repository,
  });

  final Product product;

  /// Defaults to the registered [ProductsRepository].
  final ProductsRepository? repository;

  @override
  State<ProductCatalogDialog> createState() => _ProductCatalogDialogState();
}

enum _RuleState { none, optional, required }

class _ProductCatalogDialogState extends State<ProductCatalogDialog> {
  late final ProductsRepository _repo = widget.repository ?? Get.find();
  ProductConfigurator? _schema;
  String? _error;
  bool _busy = false;
  bool _dirty = false;

  /// Website display title (shown to clients), per language. The internal CRM
  /// `name` (shown to staff) is never changed here.
  static const _titleLocales = [
    ('en', 'English'),
    ('fr', 'Français'),
    ('ar', 'العربية'),
  ];
  late final Map<String, TextEditingController> _webTitles = {
    for (final l in _titleLocales)
      l.$1: TextEditingController(text: widget.product.titleI18n?[l.$1] ?? ''),
  };
  bool _titleBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _webTitles.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _saveWebTitle() async {
    if (_titleBusy) return;
    final p = widget.product;
    setState(() {
      _titleBusy = true;
      _error = null;
    });
    try {
      await _repo.updateProduct(
        p.id,
        ProductPayload(
          name: p.name,
          description: p.description,
          isActive: p.isActive,
          packId: p.packId,
          demoUrl: p.demoUrl,
          isActiveOnWeb: p.isActiveOnWeb,
          titleI18n: {for (final e in _webTitles.entries) e.key: e.value.text},
        ),
      );
      AppFeedback.success('Website display title saved');
    } on ValidationException catch (e) {
      if (mounted) {
        setState(() => _error = [e.message, ...e.allMessages].join('\n'));
      }
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _titleBusy = false);
    }
  }

  Widget _namesSection(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Internal name (CRM, staff only)', style: context.text.labelMedium),
      const SizedBox(height: 2),
      Text(widget.product.name, style: context.text.titleSmall),
      const SizedBox(height: 12),
      Text(
        'Website display title (shown to clients)',
        style: context.text.labelMedium,
      ),
      const SizedBox(height: 6),
      for (final l in _titleLocales)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextField(
            key: ValueKey('web-title-${l.$1}'),
            controller: _webTitles[l.$1],
            textDirection: l.$1 == 'ar' ? TextDirection.rtl : null,
            decoration: InputDecoration(
              labelText: 'Website display title (shown to clients) · ${l.$2}',
              isDense: true,
            ),
          ),
        ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton(
          key: const ValueKey('web-title-save'),
          onPressed: _titleBusy ? null : _saveWebTitle,
          child: Text(tr.actionSave),
        ),
      ),
      const Divider(height: 28),
    ],
  );

  Future<void> _load() async {
    try {
      final schema = await _repo.getConfigurator(widget.product.id);
      if (mounted) setState(() => _schema = schema);
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    }
  }

  Future<void> _save() async {
    final schema = _schema;
    if (schema == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await _repo.saveConfigurator(widget.product.id, schema);
      AppFeedback.success(tr.cfgCatalogTitle);
      if (mounted) {
        setState(() {
          _schema = saved;
          _dirty = false;
        });
      }
    } on ValidationException catch (e) {
      setState(() => _error = [e.message, ...e.allMessages].join('\n'));
    } catch (e) {
      setState(() => _error = ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _edit(ProductConfigurator next) => setState(() {
    _schema = next;
    _dirty = true;
  });

  void _updatePlan(String code, ProductPlan Function(ProductPlan) change) {
    final s = _schema!;
    _edit(
      s.copyWith(
        plans: [for (final p in s.plans) p.code == code ? change(p) : p],
      ),
    );
  }

  _RuleState _stateOf(ProductPlan plan, String moduleCode) {
    final r = plan.rule(moduleCode);
    if (r == null) return _RuleState.none;
    return r.isRequired ? _RuleState.required : _RuleState.optional;
  }

  void _setRule(ProductPlan plan, ProductModule module, _RuleState state) {
    final rules = [
      for (final r in plan.rules)
        if (r.moduleCode != module.code) r,
    ];
    if (state != _RuleState.none) {
      final previous = plan.rule(module.code);
      rules.add(
        PlanModuleRule(
          moduleCode: module.code,
          isRequired: state == _RuleState.required,
          isOptional: state == _RuleState.optional,
          allowedLevels: previous?.allowedLevels ?? const [],
          defaultLevel: previous?.defaultLevel,
        ),
      );
    }
    _updatePlan(plan.code, (p) => p.copyWith(rules: rules));
  }

  Future<void> _addItem({required bool plan}) async {
    final result = await showAppDialog<(String, String, bool)>(
      _NewItemDialog(isPlan: plan),
    );
    final s = _schema;
    if (result == null || s == null) return;
    final (code, name, addon) = result;
    if (plan) {
      if (s.plan(code) != null) return;
      _edit(
        s.copyWith(
          plans: [
            ...s.plans,
            ProductPlan(code: code, name: name, sortOrder: s.plans.length),
          ],
        ),
      );
    } else {
      if (s.module(code) != null) return;
      _edit(
        s.copyWith(
          modules: [
            ...s.modules,
            ProductModule(
              code: code,
              name: name,
              isAddon: addon,
              sortOrder: s.modules.length,
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final schema = _schema;
    final locale = Localizations.localeOf(context).languageCode;
    return FormDialog(
      title: '${tr.cfgCatalogTitle} · ${widget.product.name}',
      icon: HugeIcons.strokeRoundedPackageOpen,
      width: 760,
      busy: _busy,
      errorMessage: _error,
      submitLabel: tr.actionSave,
      submitEnabled: _dirty && schema != null,
      onCancel: () => Get.back(),
      onSubmit: _save,
      child: schema == null
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _namesSection(context),
                if (schema.plans.isEmpty)
                  Text(tr.cfgCatalogEmpty, style: context.text.bodyMedium),
                for (final plan in schema.plans)
                  _planTile(schema, plan, locale),
                if (schema.modules.isNotEmpty) _linkedSection(schema, locale),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      key: const ValueKey('cfg-add-plan'),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text('${tr.actionAdd} · ${tr.cfgPlan}'),
                      onPressed: () => _addItem(plan: true),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('cfg-add-module'),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text('${tr.actionAdd} · ${tr.cfgModules}'),
                      onPressed: () => _addItem(plan: false),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  /// Hybrid products: link a module / add-on to an existing active product
  /// (e.g. GestCom's "paye" add-on to the standalone Paye product).
  Widget _linkedSection(ProductConfigurator schema, String locale) {
    final products = Get.isRegistered<LookupService>()
        ? Get.find<LookupService>().activeProducts
              .where((p) => p.id != widget.product.id)
              .toList()
        : const <Product>[];
    return ExpansionTile(
      key: const ValueKey('cfg-linked-products'),
      tilePadding: EdgeInsets.zero,
      leading: const HugeIcon(icon: HugeIcons.strokeRoundedLink01, size: 20),
      title: Text(tr.cfgLinkedProductsTitle),
      children: [
        for (final module in schema.modules)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    '${module.label(locale)}${module.isAddon ? '  ·  ${tr.cfgAddons}' : ''}',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 5,
                  child: DropdownButtonFormField<int?>(
                    key: ValueKey('cfg-link-${module.code}'),
                    initialValue:
                        products.any((p) => p.id == module.linkedProductId)
                        ? module.linkedProductId
                        : null,
                    isExpanded: true,
                    isDense: true,
                    decoration: InputDecoration(
                      labelText: tr.cfgLinkedProduct,
                      isDense: true,
                    ),
                    items: [
                      DropdownMenuItem<int?>(
                        value: null,
                        child: Text(tr.cfgNoLinkedProduct),
                      ),
                      for (final p in products)
                        DropdownMenuItem<int?>(
                          value: p.id,
                          child: Text(p.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => _edit(
                      schema.copyWith(
                        modules: [
                          for (final m in schema.modules)
                            m.code == module.code
                                ? m.withLinkedProduct(
                                    v,
                                    name: products
                                        .firstWhereOrNull((p) => p.id == v)
                                        ?.name,
                                  )
                                : m,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _planTile(
    ProductConfigurator schema,
    ProductPlan plan,
    String locale,
  ) {
    final subtitle = [
      if (plan.variantMode != PlanVariantMode.none)
        '${tr.cfgVariant}: ${plan.variantMode.name} (${plan.allowedVariants.join('/')})',
      if (!plan.allowAddons) '${tr.cfgAddons}: ✕',
    ].join(' · ');
    return ExpansionTile(
      key: ValueKey('cfg-admin-plan-${plan.code}'),
      tilePadding: EdgeInsets.zero,
      title: Text(plan.label(locale)),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: Switch(
        value: plan.isActive,
        onChanged: (v) =>
            _updatePlan(plan.code, (p) => p.copyWith(isActive: v)),
      ),
      children: [
        for (final module in schema.modules)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${module.label(locale)}${module.isAddon ? '  ·  ${tr.cfgAddons}' : ''}',
            ),
            subtitle: Text(
              [
                module.code,
                if (module.exclusiveGroup != null) module.exclusiveGroup!,
                if (module.inheritPlanVariant) tr.cfgInheritsVariant,
                if (module.linkedProductName != null)
                  '↔ ${module.linkedProductName}',
              ].join(' · '),
            ),
            trailing: SegmentedButton<_RuleState>(
              key: ValueKey('cfg-rule-${plan.code}-${module.code}'),
              showSelectedIcon: false,
              segments: [
                const ButtonSegment(value: _RuleState.none, label: Text('—')),
                ButtonSegment(
                  value: _RuleState.optional,
                  label: const Text('+'),
                ),
                ButtonSegment(
                  value: _RuleState.required,
                  label: Text(tr.cfgIncluded),
                ),
              ],
              selected: {_stateOf(plan, module.code)},
              onSelectionChanged: (s) => _setRule(plan, module, s.first),
            ),
          ),
      ],
    );
  }
}

class _NewItemDialog extends StatefulWidget {
  const _NewItemDialog({required this.isPlan});

  final bool isPlan;

  @override
  State<_NewItemDialog> createState() => _NewItemDialogState();
}

class _NewItemDialogState extends State<_NewItemDialog> {
  final _code = TextEditingController();
  final _name = TextEditingController();
  bool _addon = false;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  bool get _valid =>
      RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(_code.text) &&
      _name.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.isPlan ? tr.cfgPlan : tr.cfgModules),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Name'),
          onChanged: (_) => setState(() {}),
        ),
        TextField(
          controller: _code,
          decoration: const InputDecoration(labelText: 'code (a-z, 0-9, _)'),
          onChanged: (_) => setState(() {}),
        ),
        if (!widget.isPlan)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr.cfgAddons),
            value: _addon,
            onChanged: (v) => setState(() => _addon = v),
          ),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Get.back(), child: Text(tr.actionCancel)),
      FilledButton(
        onPressed: _valid
            ? () => Get.back(result: (_code.text, _name.text.trim(), _addon))
            : null,
        child: Text(tr.actionAdd),
      ),
    ],
  );
}
