import '../../../../core/network/api_response.dart';
import '../../../prospects/data/models/prospect.dart';
import '../../domain/customers_repository.dart';
import '../datasources/customers_remote_data_source.dart';
import '../models/customer_models.dart';
import '../models/customer_timeline.dart';

class CustomersRepositoryImpl implements CustomersRepository {
  const CustomersRepositoryImpl(this._remote);

  final CustomersRemoteDataSource _remote;

  @override
  Future<Paginated<Prospect>> getCustomers({
    String search = '',
    int page = 1,
    int perPage = 25,
    int? productId,
    CustomerMaintenanceFilter maintenance = CustomerMaintenanceFilter.all,
    CustomerPortalFilter portal = CustomerPortalFilter.all,
    CustomerSort sort = CustomerSort.convertedAt,
    bool ascending = false,
  }) => _remote.getCustomers(
    search: search,
    page: page,
    perPage: perPage,
    productId: productId,
    maintenance: maintenance,
    portal: portal,
    sort: sort,
    ascending: ascending,
  );

  @override
  Future<CustomerProfile> getCustomer(int id) => _remote.getCustomer(id);

  @override
  Future<Prospect> convertProspect(int prospectId, ConvertPayload payload) =>
      _remote.convert(prospectId, payload);

  @override
  Future<QuotaChangeResult> addQuota(int customerId, {required QuotaKind kind, required int quantity, String? note}) =>
      _remote.addQuota(customerId, kind: kind, quantity: quantity, note: note);

  @override
  Future<Paginated<TimelineItem>> getTimeline(int customerId, {String? category, int page = 1, int perPage = 200}) =>
      _remote.getTimeline(customerId, category: category, page: page, perPage: perPage);

  @override
  Future<List<Trial>> getTrials(int prospectId) =>
      _remote.getTrials(prospectId);

  @override
  Future<Trial> activateTrial(int prospectId, TrialPayload payload) =>
      _remote.activateTrial(prospectId, payload);

  @override
  Future<Trial> revokeTrial(int trialId) => _remote.revokeTrial(trialId);
}
