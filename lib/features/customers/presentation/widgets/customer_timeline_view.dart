import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../../app/l10n/l10n.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/huge_data.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/workflow_widgets.dart';
import '../../data/models/customer_timeline.dart';
import '../controllers/customers_controllers.dart';

String timelineFilterLabel(TimelineFilter f) => switch (f) {
  TimelineFilter.all => tr.chFilterAll,
  TimelineFilter.quotas => tr.chFilterQuotas,
  TimelineFilter.billing => tr.chFilterBilling,
  TimelineFilter.interventions => tr.chFilterInterventions,
  TimelineFilter.appointments => tr.chFilterAppointments,
  TimelineFilter.products => tr.chFilterProducts,
  TimelineFilter.sales => tr.chFilterSales,
};

/// Icon and accent of a timeline category.
(HugeData, Color) timelineStyle(BuildContext context, String category) {
  final crm = context.crm;
  return switch (category) {
    'quota_change' => (HugeIcons.strokeRoundedComputerDesk01, context.colors.primary),
    'conversion' => (HugeIcons.strokeRoundedUserCheck01, crm.success),
    'billing' => (HugeIcons.strokeRoundedInvoice01, crm.warning),
    'product_config' => (HugeIcons.strokeRoundedPackage, crm.info),
    'intervention' => (HugeIcons.strokeRoundedHeadset, crm.danger),
    'appointment' => (HugeIcons.strokeRoundedCalendar03, const Color(0xFF7C3AED)),
    'trial' => (HugeIcons.strokeRoundedMedicine01, const Color(0xFF0891B2)),
    'stage_change' => (HugeIcons.strokeRoundedStructure01, context.colors.secondary),
    _ => (HugeIcons.strokeRoundedNote01, context.colors.outline),
  };
}

/// Filter chips + vertical timeline. Used inline (profile tab) and as the
/// body of the full-page route.
class CustomerTimelineView extends StatelessWidget {
  const CustomerTimelineView({super.key, required this.c, this.padding = const EdgeInsetsDirectional.fromSTEB(28, 16, 28, 28)});

  final CustomerTimelineController c;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Obx(() {
    final items = c.visible;
    return ListView(
      padding: padding,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in TimelineFilter.values)
              ChoiceChip(
                key: ValueKey('timeline-filter-${f.name}'),
                label: Text(timelineFilterLabel(f)),
                selected: c.filter.value == f,
                onSelected: (_) => c.setFilter(f),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (c.state.isLoading) const LinearProgressIndicator(minHeight: 2),
        if (c.state.hasError)
          ErrorBanner(message: c.state.errorMessage.value ?? '', onRetry: c.load)
        else if (items.isEmpty && !c.state.isLoading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                tr.chTimelineEmpty,
                style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ),
          )
        else
          for (var i = 0; i < items.length; i++) _TimelineTile(items[i], isLast: i == items.length - 1),
      ],
    );
  });
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile(this.item, {required this.isLast});

  final TimelineItem item;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = timelineStyle(context, item.category);
    final route = item.routeHint;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final typeColor = item.metadata['type_color'];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.14), shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: HugeIcon(icon: icon, size: 17, color: color),
                ),
                if (!isLast) Expanded(child: Container(width: 2, color: context.colors.outlineVariant)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: route == null ? null : () => Get.toNamed(route),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(item.title, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          ),
                          if (route != null) const MirroredHugeIcon(icon: HugeIcons.strokeRoundedArrowRight01, size: 16),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (item.isQuotaChange && item.quotaBefore != null && item.quotaAfter != null)
                            StatusBadge(
                              key: ValueKey('timeline-quota-${item.id}'),
                              label: tr.chQuotaChange(
                                item.quotaBefore!,
                                item.quotaAfter!,
                                item.isDossier ? tr.chDossiers : tr.chPostes,
                                item.quotaAdded ?? (item.quotaAfter! - item.quotaBefore!),
                              ),
                              color: color,
                            ),
                          if (item.metadata['type'] is String)
                            StatusBadge(
                              label: item.metadata['type'] as String,
                              color: hexColor(typeColor is String ? typeColor : null, color),
                            ),
                          if (item.metadata['status'] is String && item.category != 'appointment')
                            StatusBadge(label: item.metadata['status'] as String, color: context.colors.outline),
                          Text(Formatters.dateTime(item.occurredAt), style: muted),
                          if ((item.actorName ?? '').isNotEmpty) Text('· ${tr.chBy(item.actorName!)}', style: muted),
                        ],
                      ),
                      if ((item.description ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(item.description!.trim(), maxLines: 6, overflow: TextOverflow.ellipsis),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
