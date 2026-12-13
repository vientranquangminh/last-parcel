import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../../../common/widgets/app_platform_confirm_dialog.dart';
import '../../data/notifier/cloud_backup.dart';
import '../../data/notifier/delivery_day_notifier.dart';
import '../../data/state/delivery_day_state.dart';

class CloudBackupPanel extends ConsumerWidget {
  const CloudBackupPanel(this.backup, {super.key});
  final CloudBackup backup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = context.localization;
    return ListenableBuilder(
      listenable: backup,
      builder: (context, child) {
        if (backup.deletionPending()) return Text(strings.deleteAccountPending);
        final saved = backup.lastSync;
        final local = backup.needsChoice ? backup.localSummary : null;
        final remote = backup.offeredSave;
        String summary(DeliveryDayState state) =>
            '${strings.gameDay(state.day)} · ${strings.deliveryCoins(state.coins)}';
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            children: [
              if (backup.busy) Text(strings.cloudWorking),
              if (backup.failed) Text(strings.cloudUnavailable),
              if (backup.needsUpdate) Text(strings.saveNewer),
              if (backup.needsChoice) ...[
                if (local != null)
                  Text(strings.cloudLocalSummary(summary(local))),
                if (remote != null)
                  Text(strings.cloudRemoteSummary(summary(remote))),
                AppPlatformTextButton(
                  text: local == null
                      ? strings.cloudStart
                      : strings.cloudKeepLocal,
                  onPressed: backup.busy
                      ? null
                      : () async {
                          if (remote != null &&
                              !await showAppConfirmDialog(
                                context,
                                message: strings.cloudReplaceConfirm,
                                confirmText: strings.cloudKeepLocal,
                                cancelText: MaterialLocalizations.of(context)
                                    .cancelButtonLabel,
                              )) {
                            return;
                          }
                          if (!context.mounted) return;
                          final applied = await backup.choose(useCloud: false);
                          if (context.mounted && applied) {
                            ref.invalidate(gameSessionProvider);
                          }
                        },
                ),
                if (remote != null)
                  AppPlatformTextButton(
                    text: strings.cloudRestore,
                    onPressed: backup.busy
                        ? null
                        : () async {
                            final applied = await backup.choose(useCloud: true);
                            if (context.mounted && applied) {
                              ref.invalidate(gameSessionProvider);
                            }
                          },
                  ),
              ] else if (backup.needsInspection)
                AppPlatformTextButton(
                  text: strings.deliveryRetry,
                  onPressed: backup.busy || backup.needsUpdate
                      ? null
                      : backup.inspect,
                )
              else ...[
                if (saved != null)
                  Text(
                    strings.cloudLastSaved(
                      MaterialLocalizations.of(context)
                          .formatShortDate(saved.toLocal()),
                      MaterialLocalizations.of(context).formatTimeOfDay(
                        TimeOfDay.fromDateTime(saved.toLocal()),
                      ),
                    ),
                  ),
                if (backup.dirty) Text(strings.cloudPending),
                AppPlatformTextButton(
                  text: strings.cloudSaveNow,
                  onPressed: backup.busy || backup.needsUpdate || !backup.dirty
                      ? null
                      : () => backup.upload(manual: true),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
