import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/network/api_exceptions.dart';
import '../../core/widgets/app_feedback.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../features/auth/presentation/pending_accounts_dialog.dart';
import '../l10n/l10n.dart';
import '../routes/app_routes.dart';
import '../services/auth/auth_service.dart';
import '../services/owner_filter_service.dart';

String roleLabel(String role) => switch (role) {
  'admin' => tr.roleAdmin,
  'manager' => tr.roleManager,
  _ => tr.roleEmployee,
};

/// Screens whose lists and figures follow the employee filter.
const ownerFilteredRoutes = {
  Routes.dashboard,
  Routes.analytics,
  Routes.prospects,
  Routes.pipeline,
  Routes.activities,
  Routes.followUps,
  Routes.customers,
  Routes.calendar,
  Routes.afterSales,
};

/// "My records / All employees / Unassigned / one colleague". Employees
/// without the "view all" permission only see "My records".
class OwnerFilterMenu extends StatelessWidget {
  const OwnerFilterMenu({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<OwnerFilterService>()) return const SizedBox.shrink();
    final filter = Get.find<OwnerFilterService>();
    final scheme = Theme.of(context).colorScheme;

    return Obx(() {
      final value = filter.owner.value;
      final label = filter.labelFor(
        value,
        meLabel: tr.ownerMine,
        allLabel: tr.ownerAll,
        unassignedLabel: tr.ownerUnassigned,
      );
      final chip = Container(
        key: const Key('owner-filter'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: value == OwnerFilterService.me
              ? scheme.surfaceContainerHighest
              : scheme.primaryContainer,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              value == OwnerFilterService.all
                  ? Icons.groups_outlined
                  : Icons.person_outline,
              size: 18,
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            if (filter.canViewOthers)
              const Icon(Icons.arrow_drop_down, size: 20),
          ],
        ),
      );

      if (!filter.canViewOthers) {
        return Tooltip(message: tr.ownerFilterLabel, child: chip);
      }

      final me = Get.find<AuthService>().employee.value?.id;
      return PopupMenuButton<String>(
        tooltip: tr.ownerFilterLabel,
        position: PopupMenuPosition.under,
        onOpened: filter.loadEmployees,
        onSelected: filter.select,
        itemBuilder: (_) => [
          _item(OwnerFilterService.me, tr.ownerMine, value),
          _item(OwnerFilterService.all, tr.ownerAll, value),
          _item(OwnerFilterService.unassigned, tr.ownerUnassigned, value),
          if (filter.employees.any((e) => e.id != me)) ...[
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              enabled: false,
              height: 28,
              child: Text(tr.ownerEmployees),
            ),
            for (final e in filter.employees.where((e) => e.id != me))
              _item(e.id.toString(), e.name, value),
          ],
        ],
        child: chip,
      );
    });
  }

  PopupMenuItem<String> _item(String value, String label, String current) =>
      PopupMenuItem<String>(
        value: value,
        child: Row(
          children: [
            Expanded(child: Text(label)),
            if (value == current) const Icon(Icons.check, size: 18),
          ],
        ),
      );
}

/// Signed-in employee: name, role, pending accounts (administrators),
/// change password and sign out.
class AccountMenu extends StatelessWidget {
  const AccountMenu({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<AuthService>()) return const SizedBox.shrink();
    final auth = Get.find<AuthService>();
    final scheme = Theme.of(context).colorScheme;

    return Obx(() {
      final employee = auth.employee.value;
      if (employee == null) return const SizedBox.shrink();
      return PopupMenuButton<String>(
        key: const Key('account-menu'),
        tooltip: '${employee.name} · ${roleLabel(employee.role)}',
        position: PopupMenuPosition.under,
        onSelected: (action) => switch (action) {
          'password' => Get.dialog<void>(const _ChangePasswordDialog()),
          'pending' => showPendingAccountsDialog(),
          _ => _signOut(auth),
        },
        itemBuilder: (_) => [
          PopupMenuItem<String>(
            enabled: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  employee.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${roleLabel(employee.role)}${employee.jobTitle != null ? ' · ${employee.jobTitle}' : ''}',
                ),
                if (employee.email != null)
                  Text(
                    employee.email!,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          const PopupMenuDivider(),
          if (employee.can('employees.manage'))
            PopupMenuItem(
              key: const Key('account-pending'),
              value: 'pending',
              child: Row(
                children: [
                  const Icon(Icons.how_to_reg_outlined, size: 18),
                  const SizedBox(width: 10),
                  Text(tr.authPendingAccounts),
                ],
              ),
            ),
          PopupMenuItem(
            value: 'password',
            child: Row(
              children: [
                const Icon(Icons.key_outlined, size: 18),
                const SizedBox(width: 10),
                Text(tr.authChangePassword),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'logout',
            child: Row(
              children: [
                const Icon(Icons.logout, size: 18),
                const SizedBox(width: 10),
                Text(tr.authSignOut),
              ],
            ),
          ),
        ],
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    employee.name,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(
                    roleLabel(employee.role),
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              const Icon(Icons.arrow_drop_down, size: 20),
            ],
          ),
        ),
      );
    });
  }

  Future<void> _signOut(AuthService auth) async {
    if (await showConfirmDialog(
      title: tr.authSignOut,
      message: tr.authSignOutConfirm,
      confirmLabel: tr.authSignOut,
    )) {
      await auth.signOut();
    }
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Get.find<AuthService>().changePassword(
        current: _current.text,
        password: _next.text,
      );
      Get.back<void>();
      AppFeedback.success(tr.authPasswordChanged);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr.authChangePassword),
    content: SizedBox(
      width: 360,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _current,
              obscureText: true,
              decoration: InputDecoration(labelText: tr.authCurrentPassword),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _next,
              obscureText: true,
              decoration: InputDecoration(
                labelText: tr.authNewPassword,
                helperText: tr.authPasswordRules,
              ),
              validator: (v) =>
                  (v == null ||
                      v.length < 10 ||
                      !RegExp(r'[A-Za-z]').hasMatch(v) ||
                      !RegExp(r'\d').hasMatch(v))
                  ? tr.authPasswordRules
                  : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Get.back<void>(),
        child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
      ),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: Text(tr.authChangePassword),
      ),
    ],
  );
}
