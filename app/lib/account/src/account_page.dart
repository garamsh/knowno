import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_notice.dart';
import '../../design/app_sheet.dart';
import '../../design/settings_list.dart';
import '../../l10n/app_localizations.dart';
import 'account_data.dart';
import 'account_service.dart';
import 'account_state.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'plan_controller.dart';
import 'plan_page.dart';
import 'providers.dart';

/// "계정": the email and [syncRow], then signing out and deleting the
/// account.
class AccountPage extends ConsumerStatefulWidget {
  const AccountPage({super.key, required this.syncRow});

  /// The row on sync, as its caller draws it.
  final Widget syncRow;

  @override
  ConsumerState<AccountPage> createState() => _AccountPageState();
}

/// The account action under way, whose row shows progress.
enum _Action { signingOut, deleting }

class _AccountPageState extends ConsumerState<AccountPage> {
  _Action? _busy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(accountStateProvider);
    final idle = _busy == null && state is SignedIn;
    return SettingsPage(
      title: l10n.accountSection,
      children: [
        SettingsGroup(
          children: [
            // The gate leaves this page once no account is signed in.
            if (state case SignedIn(:final email))
              SettingsRow(
                title: l10n.accountEmail,
                value: email ?? l10n.signedIn,
              ),
            widget.syncRow,
          ],
        ),
        SettingsGroup(
          children: [
            SettingsRow(
              title: l10n.signOut,
              trailing: _busy == _Action.signingOut
                  ? SettingsProgress(l10n.signingOut)
                  : null,
              onTap: idle ? _signOut : null,
            ),
            SettingsRow(
              title: l10n.deleteAccount,
              destructive: true,
              trailing: _busy == _Action.deleting
                  ? SettingsProgress(l10n.deletingAccount)
                  : null,
              onTap: idle ? _deleteAccount : null,
            ),
          ],
        ),
      ],
    );
  }

  /// Pushes unsynced changes, and asks before signing out when some did not
  /// arrive; then signs out and clears the device's data.
  Future<void> _signOut() async {
    final data = ref.read(accountDataProvider);
    final service = ref.read(accountServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = _Action.signingOut);
    try {
      if (!await data.push()) {
        if (!mounted || !await _confirmUnsynced()) return;
      }
      await _endSession(service, data, messenger, l10n);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// Asks before deleting the account; then deletes it, signs out and clears
  /// the device's data, without pushing first.
  Future<void> _deleteAccount() async {
    final data = ref.read(accountDataProvider);
    final service = ref.read(accountServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    // Deleting never waits on the plan: a plan not known leaves the
    // confirmation as it is.
    final storePlan = switch (ref.read(planProvider)) {
      PlanKnown(:final standing) => standing.fromStore,
      _ => false,
    };
    if (!await showAppConfirm(
      context,
      title: l10n.deleteAccountTitle,
      consequence: storePlan
          ? '${l10n.deleteAccountBody} ${l10n.deleteAccountStoreNote}'
          : l10n.deleteAccountBody,
      confirmLabel: l10n.delete,
      extra: storePlan
          ? (
              label: l10n.planManage,
              onPressed: () => manageSubscription(context, ref),
            )
          : null,
    )) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = _Action.deleting);
    final deleted = switch (service.state) {
      SignedIn(:final userId) => userId,
      _ => null,
    };
    try {
      try {
        // Cancelling the Apple sheet cancels the deletion: nothing is deleted
        // and the account stays signed in.
        if (!await service.deleteAccount()) return;
      } on AccountFailure catch (failure) {
        messenger.showSnackBar(
          AppNotice(describeDeletionFailure(l10n, failure)),
        );
        return;
      }
      await _endSession(service, data, messenger, l10n, deleted: deleted);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// Signs out, then clears the device's data, that of an account just
  /// [deleted] whole. Signing out makes the gate
  /// close this screen, so nothing here may depend on it staying mounted.
  static Future<void> _endSession(
    AccountService service,
    AccountData data,
    ScaffoldMessengerState messenger,
    AppLocalizations l10n, {
    UserId? deleted,
  }) async {
    try {
      await service.signOut();
    } on AccountFailure catch (failure) {
      messenger.showSnackBar(AppNotice(describeAccountFailure(l10n, failure)));
    }
    // A failed sign-out still ends the session on the device.
    if (service.state is! SignedIn) {
      try {
        await data.clear(deleted: deleted);
      } on AccountDataNotCleared {
        messenger.showSnackBar(AppNotice(l10n.dataNotCleared));
      }
    }
  }

  /// Whether the user signs out although some changes are not synced.
  Future<bool> _confirmUnsynced() async {
    final l10n = AppLocalizations.of(context);
    return showAppConfirm(
      context,
      title: l10n.unsyncedChangesTitle,
      consequence: l10n.unsyncedChangesBody,
      confirmLabel: l10n.signOutAnyway,
    );
  }
}
