import 'package:get/get.dart';
import '../../../../app/services/owner_filter_service.dart';

import '../../../../core/state/load_state.dart';
import '../../data/models/analytics_models.dart';
import '../../domain/analytics_repository.dart';

/// Time ranges offered by the filter bar (values are the API `range` codes).
abstract final class AnalyticsRange {
  static const month = 'month';
  static const quarter = 'quarter';
  static const year = 'year';
  static const all = 'all';

  static const values = [month, quarter, year, all];
}

class AnalyticsController extends GetxController with ReloadsOnOwnerFilter {
  AnalyticsController({required AnalyticsRepository repository})
    : _repository = repository;

  final AnalyticsRepository _repository;

  final data = Rxn<AnalyticsData>();
  final state = LoadState();
  final range = AnalyticsRange.month.obs;
  final lastUpdatedAt = Rxn<DateTime>();

  /// Optional intervention type filter of the consultation-details ranking.
  final detailTypeId = RxnInt();

  @override
  void onInit() {
    super.onInit();
    load();
  }

  @override
  Future<void> load() async {
    final requested = range.value;
    var latest = true;
    final ok = await state.run(() async {
      final result = await _repository.getAnalytics(range: requested, interventionTypeId: detailTypeId.value);
      // Ignore a slow answer if the user switched range meanwhile.
      latest = requested == range.value;
      if (latest) data.value = result;
    });
    if (ok && latest) lastUpdatedAt.value = DateTime.now();
  }

  Future<void> setDetailType(int? id) async {
    if (id == detailTypeId.value) return;
    detailTypeId.value = id;
    await load();
  }

  Future<void> setRange(String value) async {
    if (!AnalyticsRange.values.contains(value) || value == range.value) return;
    range.value = value;
    await load();
  }
}
