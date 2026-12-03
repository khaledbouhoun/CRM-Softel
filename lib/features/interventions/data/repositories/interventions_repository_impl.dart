import 'dart:typed_data';

import '../../../../core/network/api_response.dart';
import '../../../../core/utils/file_access.dart';
import '../../../../core/utils/json_utils.dart';
import '../../domain/interventions_repository.dart';
import '../datasources/interventions_remote_data_source.dart';
import '../../../workflow_settings/data/models/config_models.dart';
import '../models/intervention.dart';

class InterventionsRepositoryImpl implements InterventionsRepository {
  const InterventionsRepositoryImpl(this._remote);

  final InterventionsRemoteDataSource _remote;

  @override
  Future<Paginated<Intervention>> getInterventions(InterventionFilter filter) =>
      _remote.getInterventions(filter);

  @override
  Future<Intervention> getIntervention(int id) => _remote.getIntervention(id);

  @override
  Future<Intervention> createIntervention(InterventionPayload payload) =>
      _remote.create(payload);

  @override
  Future<Intervention> updateIntervention(
    int id, {
    int? priorityId,
    bool clearPriority = false,
    String? assignedEmployee,
    bool clearAssignee = false,
    DateTime? scheduledAt,
    bool clearSchedule = false,
    String? title,
    bool? isPublished,
    bool? allowCustomerChat,
    String? customerResolution,
  }) {
    final changes = <String, dynamic>{
      if (priorityId != null || clearPriority)
        'intervention_priority_id': priorityId,
      if (assignedEmployee != null || clearAssignee)
        'assigned_employee': clearAssignee ? null : assignedEmployee?.trim(),
      if (scheduledAt != null || clearSchedule)
        'scheduled_at': scheduledAt == null ? null : toApiDateTime(scheduledAt),
      if (title != null) 'title': title.trim(),
      'is_published': ?isPublished,
      'allow_customer_chat': ?allowCustomerChat,
      if (customerResolution != null)
        'customer_resolution': customerResolution.trim().isEmpty
            ? null
            : customerResolution.trim(),
    };
    return _remote.update(id, changes);
  }

  @override
  Future<List<AllowedTransition>> getTransitions(int id) =>
      _remote.getTransitions(id);

  @override
  Future<Intervention> transition(
    int id,
    int statusId, {
    String? customerMessage,
    String? consultationNote,
    List<int>? detailIds,
  }) {
    final text = customerMessage?.trim();
    final note = consultationNote?.trim();
    return _remote.post(id, 'transition', {
      'status_id': statusId,
      if (text != null && text.isNotEmpty) 'customer_message': text,
      if (note != null && note.isNotEmpty) 'consultation_note': note,
      'detail_ids': ?detailIds,
    });
  }

  @override
  Future<Intervention> saveConsultation(
    int id, {
    String? note,
    List<int>? detailIds,
  }) => _remote.update(id, {
    if (note != null)
      'consultation_note': note.trim().isEmpty ? null : note.trim(),
    'detail_ids': ?detailIds,
  });

  @override
  Future<List<InterventionDetail>> searchDetails({
    String search = '',
    int? interventionTypeId,
  }) => _remote.searchDetails(
    search: search,
    interventionTypeId: interventionTypeId,
  );

  @override
  Future<InterventionDetail> createDetail(
    String name, {
    int? interventionTypeId,
  }) => _remote.createDetail(name, interventionTypeId: interventionTypeId);

  @override
  Future<Intervention> addMessage(
    int id, {
    required bool customerVisible,
    required String body,
    List<PickedFile> files = const [],
    bool hotfix = false,
  }) {
    final visibility = customerVisible ? 'customer' : 'internal';
    if (files.isEmpty) {
      return _remote.post(id, 'messages', {
        'visibility': visibility,
        'body': body.trim(),
      });
    }
    return _remote.postMessageWithFiles(
      id,
      visibility: visibility,
      body: body.trim(),
      files: files,
      hotfix: hotfix && customerVisible,
    );
  }

  @override
  Future<Intervention> reopen(int id, {int? statusId, String? note}) {
    final text = note?.trim();
    return _remote.post(id, 'reopen', {
      'status_id': ?statusId,
      if (text != null && text.isNotEmpty) 'note': text,
    });
  }

  @override
  Future<Uint8List> previewAttachment(int id, int attachmentId) =>
      _remote.preview(id, attachmentId);

  @override
  Future<void> downloadAttachment(
    int id,
    int attachmentId,
    String savePath, {
    void Function(int received, int total)? onProgress,
  }) => _remote.download(id, attachmentId, savePath, onProgress: onProgress);

  @override
  Future<Intervention> publish(int id, String customerResolution) => _remote
      .post(id, 'publish', {'customer_resolution': customerResolution.trim()});

  @override
  Future<Intervention> unpublish(int id) =>
      _remote.post(id, 'unpublish', const <String, dynamic>{});
}
