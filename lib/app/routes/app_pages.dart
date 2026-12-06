import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/widgets.dart' show RouteSettings;
import 'package:get/get.dart';

import '../../core/widgets/animated_entrance.dart';
import '../../features/activities/presentation/bindings/activities_binding.dart';
import '../../features/activities/presentation/pages/activities_page.dart';
import '../../features/analytics/presentation/bindings/analytics_binding.dart';
import '../../features/analytics/presentation/pages/analytics_page.dart';
import '../../features/billing/presentation/bindings/billing_binding.dart';
import '../../features/billing/presentation/pages/billing_customer_page.dart';
import '../../features/billing/presentation/pages/billing_page.dart';
import '../../features/customers/presentation/bindings/customers_binding.dart';
import '../../features/customers/presentation/pages/customer_profile_page.dart';
import '../../features/customers/presentation/pages/customer_timeline_page.dart';
import '../../features/customers/presentation/pages/customers_page.dart';
import '../../features/dashboard/presentation/bindings/dashboard_binding.dart';
import '../../features/dashboard/presentation/pages/dashboard_page.dart';
import '../../features/employees/presentation/employees_page.dart';
import '../../features/follow_ups/presentation/bindings/follow_ups_binding.dart';
import '../../features/follow_ups/presentation/pages/follow_ups_page.dart';
import '../../features/interventions/presentation/bindings/interventions_binding.dart';
import '../../features/interventions/presentation/pages/intervention_detail_page.dart';
import '../../features/interventions/presentation/pages/interventions_page.dart';
import '../../features/news/presentation/bindings/news_binding.dart';
import '../../features/news/presentation/pages/news_page.dart';
import '../../features/pipeline/presentation/bindings/pipeline_binding.dart';
import '../../features/pipeline/presentation/pages/pipeline_page.dart';
import '../../features/products/presentation/bindings/products_binding.dart';
import '../../features/products/presentation/pages/products_page.dart';
import '../../features/prospects/presentation/bindings/prospects_binding.dart';
import '../../features/prospects/presentation/pages/prospect_details_page.dart';
import '../../features/prospects/presentation/pages/prospects_page.dart';
import '../../features/releases/presentation/bindings/releases_binding.dart';
import '../../features/releases/presentation/pages/releases_page.dart';
import '../../features/scheduling/presentation/bindings/scheduling_bindings.dart';
import '../../features/scheduling/presentation/pages/calendar_page.dart';
import '../../features/scheduling/presentation/pages/pending_requests_page.dart';
import '../../features/scheduling/presentation/pages/training_page.dart';
import '../../features/settings/presentation/bindings/settings_bindings.dart';
import '../../features/settings/presentation/pages/connection_settings_page.dart';
import '../../features/settings/presentation/pages/loss_reasons_settings_page.dart';
import '../../features/settings/presentation/pages/prospect_form_options_settings_page.dart';
import '../../features/settings/presentation/pages/stages_settings_page.dart';
import '../../features/workflow_settings/presentation/workflow_settings_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../services/auth/auth_service.dart';
import 'app_routes.dart';

abstract final class AppPages {
  static const _transition = Transition.fadeIn;

  /// Refined ease-out-cubic curve for every route transition.
  static const _curve = Curves.easeOutCubic;

  /// Top-level pages cross-fade in 200 ms, detail pages slide in 220 ms.
  /// Collapsed to zero when the OS asks to reduce motion (sampled at start-up,
  /// because route definitions have no BuildContext).
  static final _duration = AppMotion.platformReduced ? Duration.zero : AppMotion.page;
  static final _detailDuration = AppMotion.platformReduced ? Duration.zero : AppMotion.detailPage;

  /// Fallback used by `GetMaterialApp` for routes without their own duration.
  static Duration get defaultDuration => _duration;

  /// Every page except sign-in and the server settings needs a signed-in
  /// employee ([AuthGuard]); the API enforces it again on each request.
  static final pages = _guarded(<GetPage<dynamic>>[
    GetPage(
      name: Routes.login,
      page: () => const LoginPage(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.register,
      page: () => const RegisterPage(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.dashboard,
      page: () => const DashboardPage(),
      binding: DashboardBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.analytics,
      page: () => const AnalyticsPage(),
      binding: AnalyticsBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.prospects,
      page: () => const ProspectsPage(),
      binding: ProspectsBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.prospectDetails,
      page: () => const ProspectDetailsPage(),
      transition: Transition.rightToLeftWithFade,
      transitionDuration: _detailDuration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.pipeline,
      page: () => const PipelinePage(),
      binding: PipelineBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.activities,
      page: () => const ActivitiesPage(),
      binding: ActivitiesBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.followUps,
      page: () => const FollowUpsPage(),
      binding: FollowUpsBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.products,
      page: () => const ProductsPage(),
      binding: ProductsBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.customers,
      page: () => const CustomersPage(),
      binding: CustomersBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.customerTimelineDetails,
      page: () => const CustomerTimelinePage(),
      transition: Transition.rightToLeftWithFade,
      transitionDuration: _detailDuration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.customerDetails,
      page: () => const CustomerProfilePage(),
      transition: Transition.rightToLeftWithFade,
      transitionDuration: _detailDuration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.calendar,
      page: () => const CalendarPage(),
      binding: CalendarBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.training,
      page: () => const TrainingPage(),
      binding: TrainingBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.requests,
      page: () => const PendingRequestsPage(),
      binding: PendingRequestsBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.afterSales,
      page: () => const InterventionsPage(),
      binding: InterventionsBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.afterSalesDetails,
      page: () => const InterventionDetailPage(),
      transition: Transition.rightToLeftWithFade,
      transitionDuration: _detailDuration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.billing,
      page: () => const BillingPage(),
      binding: BillingBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.billingDetails,
      page: () => const BillingCustomerPage(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.releases,
      page: () => const ReleasesPage(),
      binding: ReleasesBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.news,
      page: () => const NewsPage(),
      binding: NewsBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.employees,
      page: () => const EmployeesPage(),
      binding: EmployeesBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.workflowSettings,
      page: () => const WorkflowSettingsPage(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.settings,
      page: () => const ConnectionSettingsPage(),
      binding: ConnectionSettingsBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.stagesSettings,
      page: () => const StagesSettingsPage(),
      binding: StagesSettingsBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.lossReasonsSettings,
      page: () => const LossReasonsSettingsPage(),
      binding: LossReasonsSettingsBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
    GetPage(
      name: Routes.prospectListsSettings,
      page: () => const ProspectFormOptionsSettingsPage(),
      binding: ProspectFormOptionsSettingsBinding(),
      transition: _transition,
      transitionDuration: _duration,
      curve: _curve,
    ),
  ]);

  static const _public = {Routes.login, Routes.register, Routes.settings};

  static List<GetPage<dynamic>> _guarded(List<GetPage<dynamic>> pages) => [
    for (final page in pages)
      _public.contains(page.name) ? page : page.copy(middlewares: [...?page.middlewares, AuthGuard()]),
  ];
}

/// Sends anyone without a session to the sign-in page.
class AuthGuard extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final signedIn = Get.isRegistered<AuthService>() && Get.find<AuthService>().isSignedIn;
    return signedIn ? null : const RouteSettings(name: Routes.login);
  }
}
