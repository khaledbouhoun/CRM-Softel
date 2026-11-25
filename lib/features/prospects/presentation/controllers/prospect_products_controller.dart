import 'package:get/get.dart';

import '../../../../app/services/lookup_service.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/state/load_state.dart';
import '../../../products/data/models/product_configurator.dart';
import '../../data/models/prospect.dart';
import '../../domain/prospects_repository.dart';

/// Edits only the products a prospect is interested in
/// (PUT /prospects/{id}/products).
class ProspectProductsController extends GetxController {
  ProspectProductsController({
    required ProspectsRepository repository,
    required this.lookups,
    required this.prospect,
  }) : _repository = repository;

  final ProspectsRepository _repository;
  final LookupService lookups;
  final Prospect prospect;

  final selectedIds = <int>{}.obs;

  /// Plan / variant / modules / add-ons of the configurable products.
  final configurations = <int, ProductConfiguration>{}.obs;
  final lookupState = LoadState();
  final isSubmitting = false.obs;
  final errorMessage = RxnString();

  bool get hasChanges {
    final original = prospect.products.map((p) => p.id).toSet();
    return original.length != selectedIds.length ||
        !original.containsAll(selectedIds) ||
        _configurationsChanged;
  }

  bool get _configurationsChanged {
    final saved = {
      for (final p in prospect.products)
        if (p.configuration != null) p.id: p.configuration!,
    };
    final now = {
      for (final e in configurations.entries)
        if (selectedIds.contains(e.key)) e.key: e.value,
    };
    return saved.length != now.length ||
        now.entries.any((e) => saved[e.key] != e.value);
  }

  @override
  void onInit() {
    super.onInit();
    selectedIds.addAll(prospect.products.map((p) => p.id));
    for (final p in prospect.products) {
      if (p.configuration != null) configurations[p.id] = p.configuration!;
    }
    lookupState.run(lookups.refreshProducts);
  }

  void toggle(int productId, bool selected) {
    if (selected) {
      selectedIds.add(productId);
    } else {
      selectedIds.remove(productId);
      configurations.remove(productId);
    }
    errorMessage.value = null;
  }

  void setConfiguration(int productId, ProductConfiguration configuration) {
    configurations[productId] = configuration;
    errorMessage.value = null;
  }

  Future<Prospect?> submit() async {
    if (isSubmitting.value) return null;
    isSubmitting.value = true;
    errorMessage.value = null;
    try {
      return await _repository.updateProducts(
        prospect.id,
        selectedIds.toList(),
        configurations: {
          for (final e in configurations.entries)
            if (selectedIds.contains(e.key)) e.key: e.value,
        },
      );
    } on ValidationException catch (e) {
      errorMessage.value = [e.message, ...e.allMessages].join('\n');
      return null;
    } catch (e) {
      errorMessage.value = ApiException.from(e).message;
      return null;
    } finally {
      isSubmitting.value = false;
    }
  }
}
