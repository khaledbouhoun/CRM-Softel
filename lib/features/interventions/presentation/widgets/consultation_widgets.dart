import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../../app/l10n/l10n.dart';
import '../../../../app/services/workflow_lookup_service.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../workflow_settings/data/models/config_models.dart';
import '../../domain/interventions_repository.dart';

/// State of the optional "Consultation & Details" editor: reusable topics
/// (counted in analytics) and the big free-text consultation note.
class ConsultationEditorState {
  ConsultationEditorState({
    required InterventionsRepository repository,
    required this.interventionTypeId,
    String? note,
    List<InterventionDetail> details = const [],
  }) : _repository = repository,
       note = TextEditingController(text: note ?? '') {
    selected.addAll(details);
  }

  final InterventionsRepository _repository;
  final int? interventionTypeId;
  final TextEditingController note;
  final selected = <InterventionDetail>[].obs;
  final isCreating = false.obs;

  List<int> get detailIds => selected.map((d) => d.id).toList();

  List<InterventionDetail> get _catalog {
    if (!Get.isRegistered<WorkflowLookupService>()) return const [];
    return Get.find<WorkflowLookupService>().interventionDetails
        .where((d) => d.isActive)
        .toList();
  }

  /// Active details matching [query] that are not selected yet: the
  /// intervention type's own topics first, then global ones; other types last.
  List<InterventionDetail> suggestions(String query) {
    final q = query.trim().toLowerCase();
    final typeId = interventionTypeId;
    int rank(InterventionDetail d) => d.interventionTypeId == null
        ? 1
        : (typeId != null && d.interventionTypeId == typeId ? 0 : 2);
    final list =
        _catalog
            .where(
              (d) =>
                  !selected.contains(d) &&
                  (q.isEmpty || d.name.toLowerCase().contains(q)),
            )
            .toList()
          ..sort((a, b) {
            final r = rank(a).compareTo(rank(b));
            if (r != 0) return r;
            final s = a.sortOrder.compareTo(b.sortOrder);
            return s != 0
                ? s
                : a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
    return list.take(30).toList();
  }

  /// True when [query] is not already in the catalog (case-insensitive).
  bool canAdd(String query) {
    final q = query.trim().toLowerCase();
    return q.isNotEmpty &&
        !_catalog.any((d) => d.name.toLowerCase() == q) &&
        !selected.any((d) => d.name.toLowerCase() == q);
  }

  void select(InterventionDetail d) {
    if (!selected.contains(d)) selected.add(d);
  }

  void remove(InterventionDetail d) => selected.remove(d);

  /// "+ Add to list": creates (or finds) the topic, adds it to the shared
  /// lookups and selects it right away.
  Future<void> addToList(String name) async {
    if (isCreating.value || name.trim().isEmpty) return;
    isCreating.value = true;
    try {
      final created = await _repository.createDetail(
        name.trim(),
        interventionTypeId: interventionTypeId,
      );
      if (Get.isRegistered<WorkflowLookupService>()) {
        final details = Get.find<WorkflowLookupService>().interventionDetails;
        if (!details.contains(created)) details.add(created);
      }
      select(created);
    } catch (e) {
      AppFeedback.error(ApiException.from(e).message);
    } finally {
      isCreating.value = false;
    }
  }

  void dispose() => note.dispose();
}

/// Option of the autocomplete: an existing topic or the "+ Add" action.
class _Option {
  const _Option.detail(this.detail) : addName = null;
  const _Option.add(this.addName) : detail = null;

  final InterventionDetail? detail;
  final String? addName;
}

/// Searchable topic picker (chips) + big note field.
class ConsultationEditor extends StatefulWidget {
  const ConsultationEditor({
    super.key,
    required this.state,
    this.enabled = true,
  });

  final ConsultationEditorState state;
  final bool enabled;

  @override
  State<ConsultationEditor> createState() => _ConsultationEditorState();
}

class _ConsultationEditorState extends State<ConsultationEditor> {
  final _search = TextEditingController();
  final _focus = FocusNode();

  ConsultationEditorState get s => widget.state;

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  Iterable<_Option> _options(TextEditingValue value) {
    final text = value.text;
    return [
      for (final d in s.suggestions(text)) _Option.detail(d),
      if (s.canAdd(text)) _Option.add(text.trim()),
    ];
  }

  Future<void> _picked(_Option o) async {
    if (o.detail != null) {
      s.select(o.detail!);
    } else if (o.addName != null) {
      await s.addToList(o.addName!);
    }
    _search.clear();
    if (mounted) _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Obx(
    () => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormSectionLabel(tr.ivDetailsLabel),
        if (s.selected.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final d in s.selected)
                  InputChip(
                    key: ValueKey('detail-chip-${d.id}'),
                    avatar: const HugeIcon(
                      icon: HugeIcons.strokeRoundedTag01,
                      size: 16,
                    ),
                    label: Text(d.name),
                    onDeleted: widget.enabled ? () => s.remove(d) : null,
                  ),
              ],
            ),
          ),
        RawAutocomplete<_Option>(
          textEditingController: _search,
          focusNode: _focus,
          optionsBuilder: _options,
          displayStringForOption: (o) => o.detail?.name ?? o.addName ?? '',
          onSelected: _picked,
          fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
              TextField(
                key: const ValueKey('detail-search'),
                controller: controller,
                focusNode: focusNode,
                enabled: widget.enabled && !s.isCreating.value,
                decoration: InputDecoration(
                  hintText: tr.ivDetailsSearch,
                  prefixIcon: const Padding(
                    padding: EdgeInsets.all(12),
                    child: HugeIcon(
                      icon: HugeIcons.strokeRoundedSearch01,
                      size: 18,
                    ),
                  ),
                  suffixIcon: s.isCreating.value
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : null,
                ),
                onSubmitted: (_) => onSubmitted(),
              ),
          optionsViewBuilder: (context, onSelected, options) => Align(
            alignment: AlignmentDirectional.topStart,
            child: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxHeight: 280,
                  maxWidth: 460,
                ),
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  shrinkWrap: true,
                  children: [
                    for (final o in options)
                      ListTile(
                        dense: true,
                        leading: HugeIcon(
                          icon: o.detail != null
                              ? HugeIcons.strokeRoundedTag01
                              : HugeIcons.strokeRoundedAdd01,
                          size: 18,
                          color: o.detail != null
                              ? null
                              : context.colors.primary,
                        ),
                        title: Text(
                          o.detail?.name ?? tr.ivAddToList(o.addName ?? ''),
                          style: o.detail != null
                              ? null
                              : TextStyle(
                                  color: context.colors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                        ),
                        onTap: () => onSelected(o),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const ValueKey('consultation-note'),
          controller: s.note,
          enabled: widget.enabled,
          minLines: 5,
          maxLines: 12,
          maxLength: 20000,
          keyboardType: TextInputType.multiline,
          decoration: InputDecoration(
            labelText: tr.ivConsultationNote,
            alignLabelWithHint: true,
          ),
        ),
      ],
    ),
  );
}
