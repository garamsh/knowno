import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_button.dart';
import '../../design/settings_list.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'failure.dart';
import 'providers.dart';
import 'status.dart';

/// Where sync stands, in words; null while no account is signed in.
String? _words(AppLocalizations l10n, SyncStatus status) => switch (status) {
  SyncIdle() => null,
  Syncing() => l10n.syncSyncing,
  Synced() => l10n.syncSynced,
  SyncInterrupted(failure: SyncOffline()) => l10n.syncOffline,
  SyncIncomplete() => l10n.syncIncomplete,
  SyncInterrupted() => l10n.syncFailed,
};

/// One quiet line on where sync stands, read out as it changes. Shows
/// nothing while no account is signed in.
class SyncStatusView extends ConsumerWidget {
  const SyncStatusView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(syncControllerProvider);
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder(
      valueListenable: controller.status,
      builder: (context, status, _) => switch (_words(l10n, status)) {
        null => const SizedBox.shrink(),
        final words => Semantics(
          liveRegion: true,
          child: Text(
            words,
            style: AppType.settingsNote.copyWith(
              color: AppColors.of(context).muted,
            ),
          ),
        ),
      },
    );
  }
}

/// 계정's "동기화" row: where sync stands, and, where a round was left
/// incomplete or failed, "다시 시도" under it. A device that is offline syncs
/// by itself once it is connected, and has nothing to retry.
class SyncStatusRow extends ConsumerWidget {
  const SyncStatusRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(syncControllerProvider);
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder(
      valueListenable: controller.status,
      builder: (context, status, _) {
        final retry = switch (status) {
          SyncInterrupted(failure: SyncOffline()) => false,
          SyncIncomplete() || SyncInterrupted() => true,
          SyncIdle() || Syncing() || Synced() => false,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: SettingsRow(
                title: l10n.syncTitle,
                value: _words(l10n, status),
              ),
            ),
            if (retry)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    end: AppSpace.s8,
                    bottom: AppSpace.s8,
                  ),
                  child: AppButton(
                    label: l10n.syncRetry,
                    variant: AppButtonVariant.text,
                    onPressed: controller.retry,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
