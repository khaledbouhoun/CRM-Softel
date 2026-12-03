import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../app/l10n/l10n.dart';
import '../../../../app/routes/app_routes.dart';
import '../../../../app/services/workflow_lookup_service.dart';
import '../../../../app/shell/app_shell.dart';
import '../../../../app/shell/navigation.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/state/action_result.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../../core/widgets/layout_widgets.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/workflow_widgets.dart';
import '../../../workflow_settings/data/models/config_models.dart';
import '../../data/models/intervention.dart';
import '../controllers/interventions_controllers.dart';
import '../dialogs/intervention_dialogs.dart';
import '../widgets/chat_widgets.dart';
import '../widgets/consultation_widgets.dart';

import 'package:hugeicons/hugeicons.dart';

import '../../../../core/widgets/huge_data.dart';

/// Route `/after-sales/:id`.
class InterventionDetailPage extends StatefulWidget {
  const InterventionDetailPage({super.key});

  @override
  State<InterventionDetailPage> createState() => _InterventionDetailPageState();
}

class _InterventionDetailPageState extends State<InterventionDetailPage> {
  late final int? _id = int.tryParse(Get.parameters['id'] ?? '');
  InterventionDetailController? _controller;

  @override
  void initState() {
    super.initState();
    if (_id != null) {
      final workflow = Get.find<WorkflowLookupService>()..refreshQuietly();
      _controller = Get.put(
        InterventionDetailController(
          interventionId: _id,
          repository: Get.find(),
          workflow: workflow,
        ),
        tag: 'intervention-$_id',
      );
    }
  }

  @override
  void dispose() {
    if (_id != null) {
      Get.delete<InterventionDetailController>(tag: 'intervention-$_id');
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppShell(
    route: Routes.afterSales,
    child: _controller == null
        ? ErrorView(message: tr.wfInvalidId)
        : _Body(_controller!),
  );
}

void _report(ActionResult<Intervention> result, String successMessage) {
  if (result.isSuccess) {
    AppFeedback.success(successMessage);
  } else {
    AppFeedback.error(result.error!);
  }
}

/// Employees reopen a closed intervention from the options menu: replies are
/// enabled again for both sides and the timeline records who reopened it.
Future<void> _reopen(InterventionDetailController c) async {
  final note = await showReopenDialog();
  if (note == null) return;
  _report(await c.reopen(note: note), tr.ivReopened);
}

class _Body extends StatelessWidget {
  const _Body(this.c);

  final InterventionDetailController c;

  @override
  Widget build(BuildContext context) => Obx(() {
    final i = c.intervention.value;
    if (i == null) {
      return c.state.hasError
          ? ErrorView(
              message: c.state.errorMessage.value ?? '',
              isConnectionError: c.state.isConnectionError,
              onRetry: c.load,
            )
          : LoadingView(message: tr.loadingRecord);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          leading: IconButton(
            tooltip: tr.actionBack,
            icon: const MirroredHugeIcon(
              icon: HugeIcons.strokeRoundedArrowLeft01,
            ),
            onPressed: () => Get.back(),
          ),
          title: '${i.reference} · ${i.title}',
          subtitle: joinNonEmpty([
            i.type?.name,
            i.isFromCustomer ? tr.wfSourceCustomer : tr.wfSourceEmployee,
            Formatters.dateTime(i.createdAt),
          ]),
          actions: [
            IconButton(
              tooltip: tr.actionRefresh,
              onPressed: c.load,
              icon: const HugeIcon(icon: HugeIcons.strokeRoundedRefresh),
            ),
            InterventionStatusBadge(status: i.status),
            PriorityChip(priority: i.priority),
            if (c.canReopen)
              PopupMenuButton<String>(
                enabled: !c.isBusy.value,
                icon: const HugeIcon(icon: HugeIcons.strokeRoundedMoreVertical),
                onSelected: (_) => _reopen(c),
                itemBuilder: (_) => [
                  PopupMenuItem<String>(
                    value: 'reopen',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const HugeIcon(
                        icon: HugeIcons.strokeRoundedLockOpen,
                      ),
                      title: Text(tr.ivReopen),
                    ),
                  ),
                ],
              ),
          ],
        ),
        RefreshingBar(visible: c.state.isLoading || c.isBusy.value),
        if (c.state.hasError)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(28, 0, 28, 8),
            child: ErrorBanner(
              message: tr.dataMaybeStale(c.state.errorMessage.value ?? ''),
              onRetry: c.load,
            ),
          ),
        Expanded(
          child: _Tabs(c: c, i: i),
        ),
      ],
    );
  });
}

/// Tab 1 Details & Consultation · Tab 2 Chat & Internal Notes ·
/// Tab 3 Customers & Attachments.
class _Tabs extends StatelessWidget {
  const _Tabs({required this.c, required this.i});

  final InterventionDetailController c;
  final Intervention i;

  Widget _list(List<Widget> items) => ListView(
    padding: const EdgeInsetsDirectional.fromSTEB(28, 12, 28, 28),
    children: [
      for (var k = 0; k < items.length; k++) ...[
        if (k > 0) const SizedBox(height: 16),
        items[k],
      ],
    ],
  );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 28),
          child: TabBar(
            key: const ValueKey('intervention-tabs'),
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedNote01,
                  size: 18,
                ),
                text: tr.ivTabDetails,
              ),
              Tab(
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedBubbleChat,
                  size: 18,
                ),
                text: tr.ivTabChat,
              ),
              Tab(
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedUserGroup,
                  size: 18,
                ),
                text: tr.ivTabCustomers,
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            children: [
              _list([
                _DetailsCard(i),
                _StatusCard(c: c, i: i),
                if (!i.isFromCustomer)
                  _VisibilityCard(
                    key: ValueKey(
                      'visibility-${i.id}-${i.updatedAt?.millisecondsSinceEpoch}',
                    ),
                    c: c,
                    i: i,
                  ),
                _ConsultationCard(
                  key: ValueKey(
                    'consultation-${i.id}-${i.updatedAt?.millisecondsSinceEpoch}',
                  ),
                  c: c,
                  i: i,
                ),
                if (i.isFromCustomer && i.customerResolution != null)
                  SectionCard(
                    title: tr.ivCustomerResolution,
                    icon: HugeIcons.strokeRoundedCheckmarkCircle03,
                    child: SelectableText(i.customerResolution!),
                  ),
                _TriageCard(c: c, i: i),
              ]),
              _list([_ConversationCard(c: c, i: i)]),
              _list([_CustomersCard(i), _AttachmentsCard(c: c, i: i)]),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Linked customer(s) and product.
class _CustomersCard extends StatelessWidget {
  const _CustomersCard(this.i);

  final Intervention i;

  @override
  Widget build(BuildContext context) {
    final people = i.customers.isNotEmpty ? i.customers : [?i.prospect];
    return SectionCard(
      title: tr.wfAffectedCustomers,
      icon: HugeIcons.strokeRoundedUserGroup,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (people.isEmpty)
            Text('—', style: context.text.bodyMedium)
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in people)
                  ActionChip(
                    avatar: const HugeIcon(
                      icon: HugeIcons.strokeRoundedBuilding03,
                      size: 16,
                    ),
                    label: Text(p.name),
                    onPressed: () => AppNavigation.openProspect(p.id),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          InfoRow(label: tr.fieldProduct, value: i.product?.name),
        ],
      ),
    );
  }
}

class _AttachmentsCard extends StatelessWidget {
  const _AttachmentsCard({required this.c, required this.i});

  final InterventionDetailController c;
  final Intervention i;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: tr.ivAttachmentsTitle,
    icon: HugeIcons.strokeRoundedAttachment,
    child: i.attachments.isEmpty
        ? EmptyView(compact: true, title: tr.ivNoAttachments)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final a in i.attachments)
                AttachmentTile(attachment: a, controller: c),
            ],
          ),
  );
}

/// Employee interventions: visible to client, client chat (off for group
/// interventions) and the resolution the client reads.
class _VisibilityCard extends StatefulWidget {
  const _VisibilityCard({super.key, required this.c, required this.i});

  final InterventionDetailController c;
  final Intervention i;

  @override
  State<_VisibilityCard> createState() => _VisibilityCardState();
}

class _VisibilityCardState extends State<_VisibilityCard> {
  late bool _published = widget.i.isPublished;
  late bool _chat = widget.i.allowCustomerChat;
  late final _resolution = TextEditingController(
    text: widget.i.customerResolution ?? '',
  );

  bool get _canChat => widget.i.customerCount <= 1;

  @override
  void dispose() {
    _resolution.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _report(
      await widget.c.updateVisibility(
        isPublished: _published,
        allowCustomerChat: _chat && _canChat,
        customerResolution: _resolution.text,
      ),
      tr.wfSaved,
    );
  }

  @override
  Widget build(BuildContext context) => SectionCard(
    title: tr.ivVisibilityTitle,
    icon: HugeIcons.strokeRoundedView,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.i.isPublished && widget.i.publishedAt != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: StatusBadge(
              label: tr.wfPublishedOn(
                Formatters.dateTime(widget.i.publishedAt),
              ),
              color: context.crm.success,
              icon: HugeIcons.strokeRoundedCheckmarkCircle03,
            ),
          ),
        VisibilitySwitches(
          isPublished: _published,
          allowCustomerChat: _chat,
          canAllowChat: _canChat,
          onPublished: (v) => setState(() => _published = v),
          onChat: (v) => setState(() => _chat = v),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('customer-resolution'),
          controller: _resolution,
          minLines: 2,
          maxLines: 6,
          maxLength: 10000,
          decoration: InputDecoration(
            labelText: tr.ivCustomerResolution,
            alignLabelWithHint: true,
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Obx(
            () => FilledButton.icon(
              key: const ValueKey('save-visibility'),
              onPressed: widget.c.isBusy.value ? null : _save,
              icon: const HugeIcon(
                icon: HugeIcons.strokeRoundedFloppyDisk,
                size: 18,
              ),
              label: Text(tr.actionSave),
            ),
          ),
        ),
      ],
    ),
  );
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard(this.i);

  final Intervention i;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: tr.sectionInformation,
    icon: HugeIcons.strokeRoundedInformationCircle,
    child: Column(
      children: [
        InfoRow(
          label: tr.fieldCompany,
          child: i.prospect == null
              ? Text('—', style: context.text.bodyMedium)
              : TextButton(
                  onPressed: () => AppNavigation.openProspect(i.prospect!.id),
                  child: Text(i.prospect!.name),
                ),
        ),
        InfoRow(label: tr.fieldProduct, value: i.product?.name),
        if (i.customers.isNotEmpty)
          InfoRow(
            label: tr.wfAffectedCustomers,
            value: i.customers.map((c) => c.name).join(', '),
          ),
        InfoRow(label: tr.fieldDescription, value: i.description),
        if (i.closedAt != null)
          InfoRow(label: tr.wfClosedAt, value: Formatters.dateTime(i.closedAt)),
      ],
    ),
  );
}

/// Status workflow: the picker only offers the transitions configured for
/// the current status (`GET .../transitions`).
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.c, required this.i});

  final InterventionDetailController c;
  final Intervention i;

  Future<void> _change(InterventionStatus status) async {
    if (status.isClosed || status.isDelivered) {
      // Completing: the consultation note and topics can be saved at the same time (optional).
      final consultation = ConsultationEditorState(
        repository: c.repository,
        interventionTypeId: i.type?.id,
        note: i.consultationNote,
        details: i.details,
      );
      try {
        final result = await showCompletionDialog(
          statusName: status.name,
          customerLabel: status.customerLabel,
          consultation: consultation,
        );
        if (result == null) return;
        _report(
          await c.changeStatus(
            status.id,
            customerMessage: result.message,
            consultationNote: result.note,
            detailIds: result.detailIds,
          ),
          tr.wfStatusChanged,
        );
      } finally {
        consultation.dispose();
      }
      return;
    }
    final text = await showStatusChangeDialog(
      statusName: status.name,
      customerLabel: status.customerLabel,
    );
    if (text == null) return;
    _report(
      await c.changeStatus(status.id, customerMessage: text),
      tr.wfStatusChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final options = c.allowedStatuses;
    return SectionCard(
      title: tr.wfStatusWorkflow,
      subtitle: tr.wfStatusWorkflowHint,
      icon: HugeIcons.strokeRoundedStructure01,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InfoRow(
            label: tr.wfCurrentStatus,
            child: InterventionStatusBadge(status: i.status),
          ),
          InfoRow(label: tr.wfCustomerSees, value: i.status?.customerLabel),
          const SizedBox(height: 8),
          if (options.isEmpty)
            Text(
              tr.wfNoTransitions,
              style: context.text.bodySmall?.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in options)
                  OutlinedButton(
                    onPressed: c.isBusy.value ? null : () => _change(s),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: hexColor(s.color, context.colors.outline),
                      ),
                    ),
                    child: Text(s.name),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Optional "Consultation & Details": reusable topics (stats) + big note.
class _ConsultationCard extends StatefulWidget {
  const _ConsultationCard({super.key, required this.c, required this.i});

  final InterventionDetailController c;
  final Intervention i;

  @override
  State<_ConsultationCard> createState() => _ConsultationCardState();
}

class _ConsultationCardState extends State<_ConsultationCard> {
  late final ConsultationEditorState _state = ConsultationEditorState(
    repository: widget.c.repository,
    interventionTypeId: widget.i.type?.id,
    note: widget.i.consultationNote,
    details: widget.i.details,
  );

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _report(
      await widget.c.saveConsultation(
        note: _state.note.text,
        detailIds: _state.detailIds,
      ),
      tr.ivConsultationSaved,
    );
  }

  @override
  Widget build(BuildContext context) {
    final typeHelp = widget.i.type?.description;
    return SectionCard(
      title: tr.ivConsultationTitle,
      subtitle: tr.ivConsultationHint,
      icon: HugeIcons.strokeRoundedNote01,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (typeHelp != null && typeHelp.isNotEmpty) ...[
            Text(
              '${widget.i.type!.name} — $typeHelp',
              style: context.text.bodySmall?.copyWith(
                color: context.colors.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 10),
          ],
          ConsultationEditor(state: _state),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Obx(
              () => FilledButton.icon(
                key: const ValueKey('save-consultation'),
                onPressed: widget.c.isBusy.value ? null : _save,
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedFloppyDisk,
                  size: 18,
                ),
                label: Text(tr.actionSave),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TriageCard extends StatelessWidget {
  const _TriageCard({required this.c, required this.i});

  final InterventionDetailController c;
  final Intervention i;

  @override
  Widget build(BuildContext context) {
    final workflow = c.workflow;
    return SectionCard(
      title: tr.wfTriage,
      icon: HugeIcons.strokeRoundedSettings02,
      child: Column(
        children: [
          DropdownButtonFormField<int?>(
            key: ValueKey('prio-${i.priority?.id}'),
            initialValue: i.priority?.id,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr.wfPriority),
            items: [
              DropdownMenuItem<int?>(value: null, child: Text(tr.wfNoPriority)),
              for (final p in workflow.activePriorities)
                DropdownMenuItem<int?>(
                  value: p.id,
                  child: Row(
                    children: [
                      HugeIcon(
                        icon: HugeIcons.strokeRoundedFlag01,
                        size: 16,
                        color: hexColor(p.color, context.colors.primary),
                      ),
                      const SizedBox(width: 8),
                      Text(p.name),
                    ],
                  ),
                ),
            ],
            onChanged: c.isBusy.value
                ? null
                : (v) async => _report(
                    await c.updateTriage(
                      priorityId: v,
                      clearPriority: v == null,
                    ),
                    tr.wfSaved,
                  ),
          ),
          const SizedBox(height: 12),
          EmployeeDropdown(
            value: i.assignedEmployee,
            names: workflow.employeeNames,
            onChanged: c.isBusy.value
                ? (_) {}
                : (v) async => _report(
                    await c.updateTriage(
                      assignedEmployee: v,
                      clearAssignee: v == null,
                    ),
                    tr.wfSaved,
                  ),
          ),
          const SizedBox(height: 12),
          DateTimeField(
            label: tr.wfScheduledAt,
            value: i.scheduledAt,
            clearable: true,
            enabled: !c.isBusy.value,
            onChanged: (v) async => _report(
              await c.updateTriage(scheduledAt: v, clearSchedule: v == null),
              tr.wfSaved,
            ),
          ),
        ],
      ),
    );
  }
}

/// Conversation with a hard visual split between internal notes (employee
/// only) and customer-visible replies.
class _ConversationCard extends StatelessWidget {
  const _ConversationCard({required this.c, required this.i});

  final InterventionDetailController c;
  final Intervention i;

  Future<void> _send() async {
    if (c.customerVisible.value && i.customerChatEnabled) {
      final ok = await showConfirmDialog(
        title: tr.wfConfirmCustomerReplyTitle,
        message: tr.wfConfirmCustomerReplyBody,
        confirmLabel: tr.wfSendReply,
      );
      if (!ok) return;
    }
    final visible = c.customerVisible.value && i.customerChatEnabled;
    _report(await c.sendMessage(), visible ? tr.wfReplySaved : tr.wfNoteSaved);
  }

  @override
  Widget build(BuildContext context) {
    final messages = i.messages;
    return SectionCard(
      title: tr.wfConversation,
      icon: HugeIcons.strokeRoundedBubbleChat,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (messages.isEmpty)
            EmptyView(compact: true, title: tr.wfNoMessages)
          else
            for (final m in messages)
              m.isEvent
                  ? ChatEventPill(message: m)
                  : ChatBubble(message: m, controller: c),
          const Divider(height: 28),
          // Closed: no composer, no attach button, just the explanation.
          if (i.canReply)
            _Composer(c: c, send: _send, internalOnly: !i.customerChatEnabled)
          else
            const ClosedInterventionBanner(),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.c,
    required this.send,
    this.internalOnly = false,
  });

  final InterventionDetailController c;
  final VoidCallback send;

  /// Employee intervention without client chat: internal notes only.
  final bool internalOnly;

  @override
  Widget build(BuildContext context) => Obx(() {
    final visible = !internalOnly && c.customerVisible.value;
    final crm = context.crm;
    final tint = visible ? crm.info : crm.warning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!internalOnly)
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: false,
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedLock,
                  size: 18,
                ),
                label: Text(tr.wfInternalNote),
              ),
              ButtonSegment(
                value: true,
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedView,
                  size: 18,
                ),
                label: Text(tr.wfCustomerReply),
              ),
            ],
            selected: {visible},
            onSelectionChanged: (s) => c.customerVisible.value = s.first,
          ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              HugeIcon(
                icon: visible
                    ? HugeIcons.strokeRoundedView
                    : HugeIcons.strokeRoundedLock,
                size: 18,
                color: tint,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  visible
                      ? tr.wfCustomerReplyWarning
                      : (internalOnly
                            ? tr.ivInternalOnlyHint
                            : tr.wfInternalNoteHint),
                  style: context.text.bodySmall,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: c.message,
          minLines: 3,
          maxLines: 8,
          decoration: InputDecoration(
            labelText: visible ? tr.wfCustomerReply : tr.wfInternalNote,
            alignLabelWithHint: true,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: tint.withValues(alpha: 0.6)),
            ),
          ),
        ),
        PendingFilesBar(controller: c),
        const SizedBox(height: 8),
        Row(
          children: [
            Tooltip(
              message: tr.ivAttachLimit(InterventionDetailController.maxFiles),
              child: OutlinedButton.icon(
                onPressed: c.isBusy.value
                    ? null
                    : () async {
                        final skipped = await c.pickFiles();
                        if (skipped > 0) {
                          AppFeedback.warning(
                            tr.ivAttachLimit(
                              InterventionDetailController.maxFiles,
                            ),
                          );
                        }
                      },
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedAttachment,
                  size: 18,
                ),
                label: Text(tr.ivAttachFiles),
              ),
            ),
            if (visible && c.pendingFiles.isNotEmpty) ...[
              const SizedBox(width: 8),
              FilterChip(
                avatar: const HugeIcon(
                  icon: HugeIcons.strokeRoundedFirstAidKit,
                  size: 16,
                ),
                label: Text(tr.ivHotfixLabel),
                tooltip: tr.ivHotfixHint,
                selected: c.isHotfix.value,
                onSelected: c.isBusy.value ? null : (v) => c.isHotfix.value = v,
              ),
            ],
            const Spacer(),
            FilledButton.icon(
              onPressed: c.isBusy.value ? null : send,
              icon: HugeIcon(
                icon: visible
                    ? HugeIcons.strokeRoundedSent
                    : HugeIcons.strokeRoundedNoteAdd,
                size: 18,
              ),
              label: Text(visible ? tr.wfSendReply : tr.wfAddNote),
            ),
          ],
        ),
      ],
    );
  });
}
