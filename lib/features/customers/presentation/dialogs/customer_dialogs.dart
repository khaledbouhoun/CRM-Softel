import '../../../products/presentation/dialogs/product_configurator_dialog.dart';
import '../../../products/presentation/widgets/product_config_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../app/l10n/l10n.dart';
import '../../../../app/services/lookup_service.dart';
import '../../../../app/services/workflow_lookup_service.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../products/domain/products_repository.dart';
import '../../../prospects/data/models/prospect.dart';
import '../../data/models/customer_models.dart';
import '../../data/models/customer_timeline.dart';
import '../controllers/customers_controllers.dart';

import 'package:hugeicons/hugeicons.dart';
/// "Convert prospect to customer": choose the purchased products and an
/// optional note. Resolves with the converted prospect, or null.
Future<Prospect?> showConvertProspectDialog(Prospect prospect) async {
  final lookups = Get.find<LookupService>();
  // The catalog carries the configurator schema (plans / modules); the
  // prospect's own product copies do not, so make sure it is loaded first.
  if (lookups.products.isEmpty) {
    try {
      await lookups.ensureLoaded();
    } catch (_) {
      // Offline: the dialog still works with the prospect's own products.
    }
  }
  return showControllerDialog<ConvertProspectController, Prospect>(
    controller: ConvertProspectController(
      repository: Get.find(),
      prospect: prospect,
      // Lets the checklist enforce "one product per pack".
      catalog: lookups.products.toList(),
    ),
    builder: (c) => _ConvertDialog(c),
  );
}

class _ConvertDialog extends StatelessWidget {
  const _ConvertDialog(this.c);

  final ConvertProspectController c;

  Future<void> _submit() async {
    final converted = await c.submit();
    if (converted != null) Get.back(result: converted);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // Catalog copies (with the configurator) win over the prospect's
      // lightweight copies; linked products stay listed even if deactivated.
      final products = c.products;
      return FormDialog(
        title: tr.wfConvertTitle,
        icon: HugeIcons.strokeRoundedSecurityCheck,
        busy: c.isSubmitting.value,
        errorMessage: c.errorMessage.value,
        submitLabel: tr.actionConfirm,
        submitEnabled: !c.alreadyCustomer.value,
        onCancel: () => Get.back(),
        onSubmit: _submit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr.wfConvertIntro(c.prospect.companyName),
              style: context.text.bodyMedium,
            ),
            const SizedBox(height: 14),
            FormSectionLabel(tr.wfPurchasedProducts),
            if (products.isEmpty)
              Text(
                tr.noProducts,
                style: context.text.bodySmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              )
            else
              for (final p in products)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(p.name),
                  value: c.selectedProductIds.contains(p.id),
                  secondary: p.packName == null
                      ? null
                      : Tooltip(
                          message: tr.prPackHint,
                          child: Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(p.packName!),
                          ),
                        ),
                  onChanged: (v) async {
                    final checked = v ?? false;
                    if (checked && p.isConfigurable) {
                      // Plan products need their licence before they can be bought.
                      final cfg = await showProductConfiguratorDialog(
                        p,
                        initial: c.configurations[p.id],
                      );
                      if (cfg == null) return;
                      c.setConfiguration(p.id, cfg);
                    }
                    final dropped = c.toggleProduct(p.id, checked);
                    if (dropped.isNotEmpty) {
                      AppFeedback.warning(
                        tr.prPackReplaced(dropped.map((e) => e.name).join(', ')),
                      );
                    }
                  },
                ),
            for (final p in products.where(
              (p) => p.isConfigurable && c.selectedProductIds.contains(p.id),
            ))
              Padding(
                key: ValueKey('convert-cfg-${p.id}'),
                padding: const EdgeInsetsDirectional.only(start: 40, bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: c.configurations[p.id] == null
                          ? Text(
                              tr.cfgNotConfigured,
                              style: context.text.bodySmall?.copyWith(
                                color: context.colors.error,
                              ),
                            )
                          : ProductConfigSummary(
                              configuration: c.configurations[p.id]!,
                            ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final cfg = await showProductConfiguratorDialog(
                          p,
                          initial: c.configurations[p.id],
                        );
                        if (cfg != null) c.setConfiguration(p.id, cfg);
                      },
                      child: Text(tr.cfgConfigure),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            FormSectionLabel('${tr.chPostes} / ${tr.chDossiers}'),
            Text(
              tr.chConvertQuotasHint,
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: const ValueKey('convert-workstations'),
                    controller: c.workstations,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: ConvertProspectController.validateCount,
                    decoration: InputDecoration(
                      labelText: '${tr.chPostes} *',
                      prefixIcon: const Padding(
                        padding: EdgeInsets.all(12),
                        child: HugeIcon(icon: HugeIcons.strokeRoundedComputerDesk01, size: 18),
                      ),
                      errorText: c.serverErrors['workstations_count'],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: const ValueKey('convert-dossiers'),
                    controller: c.dossiers,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: ConvertProspectController.validateCount,
                    decoration: InputDecoration(
                      labelText: '${tr.chDossiers} *',
                      prefixIcon: const Padding(
                        padding: EdgeInsets.all(12),
                        child: HugeIcon(icon: HugeIcons.strokeRoundedFolder01, size: 18),
                      ),
                      errorText: c.serverErrors['dossiers_count'],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: c.note,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: tr.wfConversionNote,
                alignLabelWithHint: true,
                errorText: c.serverErrors['note'],
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// "+ Add Poste / Dossier": staff increase the customer's quotas. Resolves
/// with the new totals, or null when cancelled.
Future<QuotaChangeResult?> showAddCustomerQuotaDialog({
  required int customerId,
  required int currentWorkstations,
  required int currentDossiers,
}) =>
    showControllerDialog<AddQuotaController, QuotaChangeResult>(
      controller: AddQuotaController(
        repository: Get.find(),
        customerId: customerId,
        currentWorkstations: currentWorkstations,
        currentDossiers: currentDossiers,
      ),
      builder: (c) => _AddQuotaDialog(c),
    );

class _AddQuotaDialog extends StatelessWidget {
  const _AddQuotaDialog(this.c);

  final AddQuotaController c;

  Future<void> _submit() async {
    final result = await c.submit();
    if (result != null) Get.back(result: result);
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final label = c.kind.value == QuotaKind.workstation ? tr.chPostes : tr.chDossiers;
    final added = c.quantityValue.value;
    return FormDialog(
      title: tr.chAddQuotaTitle,
      icon: HugeIcons.strokeRoundedAddSquare,
      width: 480,
      busy: c.isSubmitting.value,
      errorMessage: c.errorMessage.value,
      submitLabel: tr.actionAdd,
      onCancel: () => Get.back(),
      onSubmit: _submit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FormSectionLabel(tr.chQuotaKind),
          SegmentedButton<QuotaKind>(
            segments: [
              ButtonSegment(
                value: QuotaKind.workstation,
                icon: const HugeIcon(icon: HugeIcons.strokeRoundedComputerDesk01, size: 18),
                label: Text(tr.chPosteOne),
              ),
              ButtonSegment(
                value: QuotaKind.dossier,
                icon: const HugeIcon(icon: HugeIcons.strokeRoundedFolder01, size: 18),
                label: Text(tr.chDossierOne),
              ),
            ],
            selected: {c.kind.value},
            onSelectionChanged: (s) => c.kind.value = s.first,
          ),
          const SizedBox(height: 14),
          TextFormField(
            key: const ValueKey('quota-quantity'),
            controller: c.quantity,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: c.validateQuantity,
            onChanged: c.onQuantityChanged,
            decoration: InputDecoration(
              labelText: tr.chQuotaQuantity,
              helperText: '$label · ${tr.chQuotaPreview(c.current, c.current + (added > 0 ? added : 0))}',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: c.note,
            minLines: 3,
            maxLines: 6,
            maxLength: 2000,
            decoration: InputDecoration(labelText: tr.chQuotaNote, alignLabelWithHint: true),
          ),
        ],
      ),
    );
  });
}

/// Activates trial access for [prospectId]. Resolves with the new trial.
Future<Trial?> showTrialDialog({
  required int prospectId,
  int? productId,
  List<int>? productIds,
  String? notes,
}) async {
  final workflow = Get.find<WorkflowLookupService>();
  try {
    await workflow.ensureLoaded();
  } catch (_) {
    // The dialog still works without the default duration.
  }
  final scheduling = workflow.scheduling.value;
  return showControllerDialog<TrialFormController, Trial>(
    controller: TrialFormController(
      repository: Get.find(),
      prospectId: prospectId,
      initialProductId: productId,
      initialProductIds: productIds,
      initialNotes: notes,
      productsRepository: Get.find<ProductsRepository>(),
      defaultDays: scheduling?.trialDefaultDays,
    ),
    builder: (c) => _TrialDialog(c),
  );
}

class _TrialDialog extends StatelessWidget {
  const _TrialDialog(this.c);

  final TrialFormController c;

  Future<void> _submit() async {
    final trial = await c.submit();
    if (trial != null) Get.back(result: trial);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final products = c.products.toList();
      final selected = c.selectedProduct;
      final showMultiCheck = products.length > 1;

      return FormDialog(
        title: tr.wfNewTrial,
        icon: HugeIcons.strokeRoundedMedicine01,
        busy: c.isSubmitting.value,
        errorMessage: c.errorMessage.value,
        submitLabel: tr.actionConfirm,
        onCancel: () => Get.back(),
        onSubmit: _submit,
        child: Form(
          key: c.formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (c.productsError.value != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    c.productsError.value!,
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.error,
                    ),
                  ),
                ),
              if (showMultiCheck) ...[
                Text(
                  tr.interestedProducts,
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: context.colors.outlineVariant),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      for (int i = 0; i < products.length; i++) ...[
                        if (i > 0)
                          Divider(height: 1, color: context.colors.outlineVariant),
                        CheckboxListTile(
                          value: c.selectedProductIds.contains(products[i].id),
                          onChanged: (v) => c.toggleProduct(products[i].id, v ?? false),
                          title: Text(
                            products[i].name,
                            style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          subtitle: products[i].hasDemo &&
                                  products[i].demoUrl != null &&
                                  products[i].demoUrl!.isNotEmpty
                              ? Text(
                                  products[i].demoUrl!,
                                  style: context.text.bodySmall?.copyWith(color: context.colors.primary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                )
                              : null,
                          controlAffinity: ListTileControlAffinity.leading,
                          dense: true,
                        ),
                      ],
                    ],
                  ),
                ),
                if (c.selectedProductIds.isEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 6, start: 4),
                    child: Text(
                      tr.wfSelectProduct,
                      style: context.text.bodySmall?.copyWith(color: context.colors.error),
                    ),
                  ),
                const SizedBox(height: 14),
              ] else ...[
                DropdownButtonFormField<int>(
                  key: ValueKey('trial-product-${products.length}'),
                  initialValue: c.productId.value,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: tr.fieldProduct,
                    helperText: products.isEmpty && !c.isLoadingProducts.value
                        ? tr.prNoDemoProducts
                        : tr.prFilteredByCustomer,
                  ),
                  items: [
                    for (final p in products)
                      DropdownMenuItem(value: p.id, child: Text(p.name)),
                  ],
                  onChanged: (v) {
                    c.productId.value = v;
                    c.selectedProductIds.clear();
                    if (v != null) c.selectedProductIds.add(v);
                  },
                ),
                const SizedBox(height: 14),
                InputDecorator(
                  decoration: InputDecoration(
                    labelText: tr.prDemoLink,
                    helperText: selected == null
                        ? null
                        : (selected.hasDemo ? tr.prDemoLinkHint : tr.prNoDemoLink),
                    prefixIcon: const Padding(
                      padding: EdgeInsets.all(8),
                      child: HugeIcon(icon: HugeIcons.strokeRoundedLink01, size: 18),
                    ),
                  ),
                  child: SelectableText(
                    selected?.demoUrl ?? '—',
                    style: context.text.bodyMedium,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Row(
                children: [
                  Text(
                    tr.wfTrialStarts,
                    style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                  const Spacer(),
                  Wrap(
                    spacing: 6,
                    children: [
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('7d'),
                        onPressed: () => c.setDurationDays(7),
                      ),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('14d'),
                        onPressed: () => c.setDurationDays(14),
                      ),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('30d'),
                        onPressed: () => c.setDurationDays(30),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FormRow(
                children: [
                  DateTimeField(
                    label: tr.wfTrialStarts,
                    value: c.startsAt.value,
                    onChanged: (v) => c.startsAt.value = v,
                  ),
                  DateTimeField(
                    label: tr.wfTrialEnds,
                    value: c.endsAt.value,
                    clearable: true,
                    errorText: c.endError,
                    onChanged: (v) => c.endsAt.value = v,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: c.notes,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: tr.wfInternalNotes,
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}
