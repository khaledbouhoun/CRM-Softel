import '../data/models/analytics_models.dart';

/// [range] is one of `month`, `quarter`, `year`, `all`.
abstract interface class AnalyticsRepository {
  /// [interventionTypeId] narrows the consultation-details ranking (`support.by_detail`).
  Future<AnalyticsData> getAnalytics({String range = 'month', int? interventionTypeId});
}
