import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../app/l10n/l10n.dart';
import '../../../app/services/auth/auth_service.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/confirm_dialog.dart';
import 'auth_widgets.dart';

/// Administrators: approve or reject self-registered accounts. The server
/// checks the `employees.manage` permission again on every call.
Future<void> showPendingAccountsDialog() =>
    Get.dialog<void>(const PendingAccountsDialog());

class PendingAccountsDialog extends StatefulWidget {
  const PendingAccountsDialog({super.key});

  @override
  State<PendingAccountsDialog> createState() => _PendingAccountsDialogState();
}

class _PendingAccountsDialogState extends State<PendingAccountsDialog> {
  final _auth = Get.find<AuthService>();
  List<PendingAccount>? _accounts;
  String? _error;
  final _busy = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final accounts = await _auth.pendingAccounts();
      if (mounted) setState(() => _accounts = accounts);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _decide(PendingAccount account, {required bool approve}) async {
    if (!approve &&
        !await showConfirmDialog(
          title: tr.authRejectTitle,
          message: tr.authRejectMessage(account.name),
          confirmLabel: tr.authReject,
          destructive: true,
        )) {
      return;
    }
    setState(() => _busy.add(account.id));
    try {
      approve
          ? await _auth.approveAccount(account.id)
          : await _auth.rejectAccount(account.id);
      if (!mounted) return;
      setState(
        () => _accounts = [
          for (final a in _accounts ?? const <PendingAccount>[])
            if (a.id != account.id) a,
        ],
      );
      AppFeedback.success(
        approve
            ? tr.authApprovedNotice(account.name)
            : tr.authRejectedNotice(account.name),
      );
    } on ApiException catch (e) {
      AppFeedback.error(e);
    } finally {
      if (mounted) setState(() => _busy.remove(account.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accounts = _accounts;

    Widget body;
    if (_error != null) {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthErrorBanner(
            message: _error!,
            bannerKey: const Key('pending-error'),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(onPressed: _load, child: Text(tr.actionRetry)),
          ),
        ],
      );
    } else if (accounts == null) {
      body = const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (accounts.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          tr.authPendingEmpty,
          key: const Key('pending-empty'),
          textAlign: TextAlign.center,
          style: TextStyle(color: theme.hintColor),
        ),
      );
    } else {
      body = ListView.separated(
        shrinkWrap: true,
        itemCount: accounts.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final a = accounts[i];
          final busy = _busy.contains(a.id);
          final when = a.registeredAt == null
              ? ''
              : ' · ${tr.authRegisteredOn(DateFormat.yMd().add_Hm().format(a.registeredAt!.toLocal()))}';
          return ListTile(
            key: Key('pending-${a.id}'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              a.viaGoogle
                  ? Icons.account_circle_outlined
                  : Icons.person_add_alt,
            ),
            title: Text(a.name),
            subtitle: Text(
              '${a.email}\n${a.viaGoogle ? tr.authViaGoogle : tr.authViaForm}$when',
            ),
            isThreeLine: true,
            trailing: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Wrap(
                    spacing: 6,
                    children: [
                      TextButton(
                        key: Key('reject-${a.id}'),
                        onPressed: () => _decide(a, approve: false),
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.error,
                        ),
                        child: Text(tr.authReject),
                      ),
                      FilledButton(
                        key: Key('approve-${a.id}'),
                        onPressed: () => _decide(a, approve: true),
                        child: Text(tr.authApprove),
                      ),
                    ],
                  ),
          );
        },
      );
    }

    return AlertDialog(
      title: Text(tr.authPendingAccounts),
      content: SizedBox(width: 520, child: body),
      actions: [TextButton(onPressed: Get.back, child: Text(tr.actionClose))],
    );
  }
}
