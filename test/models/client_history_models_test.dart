import 'package:flutter_test/flutter_test.dart';
import 'package:softel_crm/features/analytics/data/models/analytics_models.dart';
import 'package:softel_crm/features/billing/data/models/billing_models.dart';
import 'package:softel_crm/features/customers/data/models/customer_timeline.dart';
import 'package:softel_crm/features/interventions/data/models/intervention.dart';
import 'package:softel_crm/features/prospects/data/models/prospect.dart';
import 'package:softel_crm/features/workflow_settings/data/models/config_models.dart';

void main() {
  group('client quotas', () {
    test('prospect carries Postes / Dossiers (0 for legacy rows)', () {
      final p = Prospect.fromJson({'id': 1, 'name': 'Atlas', 'workstations_count': 4, 'dossiers_count': 2});
      expect(p.workstationsCount, 4);
      expect(p.dossiersCount, 2);
      expect(Prospect.fromJson({'id': 2, 'name': 'Old'}).workstationsCount, 0);
    });

    test('renewal requests no longer carry quotas; the billing customer does', () {
      final b = CustomerBilling.fromJson({
        'customer': {'id': 7, 'name': 'X', 'workstations_count': 6, 'dossiers_count': 3},
        'renewal_requests': [
          {'id': 1, 'years': 2, 'status': 'pending_quote'},
        ],
      });
      expect(b.workstationsCount, 6);
      expect(b.dossiersCount, 3);
      expect(b.renewalRequests.single.years, 2);
    });

    test('quota change result', () {
      final r = QuotaChangeResult.fromJson({'workstations_count': 3, 'dossiers_count': 4});
      expect(r.workstationsCount, 3);
      expect(r.dossiersCount, 4);
    });
  });

  group('timeline', () {
    test('parses a quota addition with before / added / after', () {
      final item = TimelineItem.fromJson({
        'id': 'event:3', 'source': 'event', 'category': 'quota_change', 'event_type': 'dossier_added',
        'title': '+2 Dossier(s) (2 → 4)', 'description': 'New branch',
        'metadata': {'kind': 'dossier', 'before': 2, 'added': 2, 'after': 4},
        'actor_name': 'Amina', 'occurred_at': '2026-11-30T10:00:00+01:00', 'related_id': null, 'related_route_hint': null,
      });
      expect(item.isQuotaChange, isTrue);
      expect(item.isDossier, isTrue);
      expect([item.quotaBefore, item.quotaAdded, item.quotaAfter], [2, 2, 4]);
      expect(item.actorName, 'Amina');
      expect(item.occurredAt, isNotNull);
    });

    test('filters map to server categories', () {
      expect(TimelineFilter.quotas.serverCategory, 'quota_change');
      expect(TimelineFilter.appointments.serverCategory, isNull);
      expect(TimelineFilter.appointments.matches('trial'), isTrue);
      expect(TimelineFilter.all.matches('billing'), isTrue);
      expect(TimelineFilter.billing.matches('intervention'), isFalse);
    });

    test('an intervention item keeps its route hint', () {
      final item = TimelineItem.fromJson({
        'id': 'intervention:9', 'source': 'intervention', 'category': 'intervention', 'event_type': 'intervention_created',
        'title': 'EMS', 'metadata': <String, dynamic>{}, 'related_id': 9, 'related_route_hint': '/after-sales/9',
      });
      expect(item.routeHint, '/after-sales/9');
      expect(item.relatedId, 9);
    });
  });

  group('consultation details', () {
    test('intervention carries the consultation note and details', () {
      final i = Intervention.fromJson({
        'id': 1, 'reference': 'INT-1', 'source': 'employee', 'title': 't',
        'consultation_note': 'Explained EMS',
        'details': [
          {'id': 4, 'name': 'EMS', 'intervention_type_id': null},
          {'id': 5, 'name': 'Erreur TVA', 'intervention_type_id': 2},
        ],
      });
      expect(i.consultationNote, 'Explained EMS');
      expect(i.details.map((d) => d.name), ['EMS', 'Erreur TVA']);
      expect(i.details.last.interventionTypeId, 2);
      expect(i.copyWithMessages(const []).details, hasLength(2));
    });

    test('intervention type exposes its definition', () {
      final t = InterventionType.fromJson({'id': 1, 'code': 'bug', 'name': 'Bug', 'description': 'Erreurs logicielles'});
      expect(t.description, 'Erreurs logicielles');
    });

    test('support analytics parses by_detail', () {
      final s = SupportAnalytics.fromJson({
        'by_detail': [
          {'id': 4, 'name': 'EMS', 'intervention_type_id': null, 'count': 2},
          {'id': 6, 'name': 'Cobian', 'intervention_type_id': null, 'count': 1},
        ],
      });
      expect(s.byDetail.map((d) => d.count), [2, 1]);
      expect(s.byDetail.first.name, 'EMS');
    });
  });
}
