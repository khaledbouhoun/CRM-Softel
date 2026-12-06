import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_response.dart';
import 'auth/auth_service.dart';
import 'auth/current_employee.dart';

/// The employee filter shared by every list, the calendar, the dashboard and
/// analytics: `me` (default), `all`, `unassigned` or one employee's id.
///
/// The choice is kept between screens and launches, but it always falls back
/// to `me` when the signed-in employee may not use it (for example after an
/// administrator withdrew "view all"). The CRM checks every value again.
class OwnerFilterService extends GetxService {
  OwnerFilterService({
    required ApiClient api,
    required AuthService auth,
    GetStorage? box,
  }) : _api = api,
       _auth = auth,
       _box = box;

  final ApiClient _api;
  final AuthService _auth;
  final GetStorage? _box;

  static const me = 'me';
  static const all = 'all';
  static const unassigned = 'unassigned';
  static const _storageKey = 'owner_filter';

  final owner = me.obs;
  final employees = <EmployeeOption>[].obs;

  bool get canViewOthers => _auth.employee.value?.canViewAll ?? false;

  @override
  void onInit() {
    super.onInit();
    ever(_auth.employee, (_) => _onEmployeeChanged());
    _onEmployeeChanged();
  }

  /// Value sent to the API (always explicit, so the server never guesses).
  String get queryValue => owner.value;

  void select(String value) {
    final next = _allowed(value) ? value : me;
    if (next == owner.value) return;
    owner.value = next;
    _box?.write(_storageKey, next);
  }

  Future<void> loadEmployees() async {
    try {
      employees.assignAll(
        ApiResponse.list(await _api.get('/employees'), EmployeeOption.fromJson),
      );
    } catch (_) {
      // The filter still offers "me" / "all" without the list.
    }
  }

  String labelFor(
    String value, {
    required String meLabel,
    required String allLabel,
    required String unassignedLabel,
  }) {
    switch (value) {
      case me:
        return meLabel;
      case all:
        return allLabel;
      case unassigned:
        return unassignedLabel;
    }
    final id = int.tryParse(value);
    return employees.firstWhereOrNull((e) => e.id == id)?.name ?? meLabel;
  }

  void _onEmployeeChanged() {
    final current = _auth.employee.value;
    if (current == null) {
      owner.value = me;
      employees.clear();
      return;
    }
    final saved = _box?.read<String>(_storageKey) ?? me;
    owner.value = _allowed(saved) ? saved : me;
    loadEmployees();
  }

  bool _allowed(String value) {
    if (value == me || value == _auth.employee.value?.id.toString()) {
      return true;
    }
    if (!canViewOthers) return false;
    return value == all || value == unassigned || int.tryParse(value) != null;
  }
}

/// Mixed into list/statistics controllers: when the employee filter changes,
/// [load] runs again so lists, counters and charts follow it.
mixin ReloadsOnOwnerFilter on GetxController {
  Worker? _ownerWorker;

  Future<void> load();

  @override
  void onReady() {
    super.onReady();
    if (Get.isRegistered<OwnerFilterService>()) {
      _ownerWorker = ever(Get.find<OwnerFilterService>().owner, (_) => load());
    }
  }

  @override
  void onClose() {
    _ownerWorker?.dispose();
    super.onClose();
  }
}
