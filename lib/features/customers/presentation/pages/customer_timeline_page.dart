import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../../app/l10n/l10n.dart';
import '../../../../app/routes/app_routes.dart';
import '../../../../app/shell/app_shell.dart';
import '../../../../core/widgets/huge_data.dart';
import '../../../../core/widgets/layout_widgets.dart';
import '../../../../core/widgets/state_views.dart';
import '../controllers/customers_controllers.dart';
import '../widgets/customer_timeline_view.dart';

/// Route `/customers/:id/timeline`: full-page client event history.
class CustomerTimelinePage extends StatefulWidget {
  const CustomerTimelinePage({super.key});

  @override
  State<CustomerTimelinePage> createState() => _CustomerTimelinePageState();
}

class _CustomerTimelinePageState extends State<CustomerTimelinePage> {
  late final int? _id = int.tryParse(Get.parameters['id'] ?? '');
  late final String _name = Get.parameters['name'] ?? '';
  CustomerTimelineController? _controller;

  String get _tag => 'customer-timeline-page-$_id';

  @override
  void initState() {
    super.initState();
    if (_id != null) {
      _controller = Get.put(CustomerTimelineController(repository: Get.find(), customerId: _id), tag: _tag);
    }
  }

  @override
  void dispose() {
    if (_id != null) Get.delete<CustomerTimelineController>(tag: _tag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppShell(
    route: Routes.customers,
    child: _controller == null
        ? ErrorView(message: tr.invalidProspectId)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                leading: IconButton(
                  tooltip: tr.actionBack,
                  icon: const MirroredHugeIcon(icon: HugeIcons.strokeRoundedArrowLeft01),
                  onPressed: () => Get.back(),
                ),
                title: _name.isEmpty ? tr.chEventTimeline : tr.chTimelineTitle(_name),
                actions: [
                  IconButton(
                    tooltip: tr.actionRefresh,
                    onPressed: _controller!.load,
                    icon: const HugeIcon(icon: HugeIcons.strokeRoundedRefresh),
                  ),
                ],
              ),
              Expanded(child: CustomerTimelineView(c: _controller!)),
            ],
          ),
  );
}
