import '../../../../core/utils/json_utils.dart';

/// Filter chips of the client event timeline. [apiCategories] are the
/// server `category` values the chip covers (empty = everything).
enum TimelineFilter {
  all([]),
  quotas(['quota_change']),
  billing(['billing']),
  interventions(['intervention']),
  appointments(['appointment', 'trial']),
  products(['product_config', 'conversion']),
  sales(['stage_change', 'activity', 'note', 'portal']);

  const TimelineFilter(this.apiCategories);
  final List<String> apiCategories;

  /// Single server-side category when the chip maps to exactly one; otherwise
  /// the full feed is fetched and filtered locally.
  String? get serverCategory => apiCategories.length == 1 ? apiCategories.first : null;

  bool matches(String category) => apiCategories.isEmpty || apiCategories.contains(category);
}

/// One entry of `GET /customers/{id}/timeline` (persistent register, stage
/// changes, activities, interventions, appointments and trials).
class TimelineItem {
  const TimelineItem({
    required this.id,
    required this.source,
    required this.category,
    required this.eventType,
    required this.title,
    this.description,
    this.metadata = const {},
    this.actorName,
    this.occurredAt,
    this.relatedId,
    this.routeHint,
  });

  final String id;
  final String source;
  final String category;
  final String eventType;
  final String title;
  final String? description;
  final JsonMap metadata;
  final String? actorName;
  final DateTime? occurredAt;
  final int? relatedId;

  /// CRM route to open on tap (`/after-sales/12`, `/billing/7`, ...).
  final String? routeHint;

  bool get isQuotaChange => eventType == 'workstation_added' || eventType == 'dossier_added';

  /// Before → after of a Postes / Dossiers addition.
  int? get quotaBefore => asIntOrNull(metadata['before']);
  int? get quotaAdded => asIntOrNull(metadata['added']);
  int? get quotaAfter => asIntOrNull(metadata['after']);
  bool get isDossier => metadata['kind'] == 'dossier';

  factory TimelineItem.fromJson(JsonMap json) => TimelineItem(
    id: asString(json['id']),
    source: asString(json['source']),
    category: asString(json['category']),
    eventType: asString(json['event_type']),
    title: asString(json['title']),
    description: asStringOrNull(json['description']),
    metadata: asMapOrNull(json['metadata']) ?? const <String, dynamic>{},
    actorName: asStringOrNull(json['actor_name']),
    occurredAt: asDateTimeOrNull(json['occurred_at']),
    relatedId: asIntOrNull(json['related_id']),
    routeHint: asStringOrNull(json['related_route_hint']),
  );
}

/// `POST /customers/{id}/quotas` answer: the new totals.
class QuotaChangeResult {
  const QuotaChangeResult({required this.workstationsCount, required this.dossiersCount});

  final int workstationsCount;
  final int dossiersCount;

  factory QuotaChangeResult.fromJson(JsonMap json) => QuotaChangeResult(
    workstationsCount: asInt(json['workstations_count']),
    dossiersCount: asInt(json['dossiers_count']),
  );
}

/// What staff add on the customer profile.
enum QuotaKind {
  workstation('workstation'),
  dossier('dossier');

  const QuotaKind(this.apiValue);
  final String apiValue;
}
