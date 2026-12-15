import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/utils/game_diagnostics.dart';
import '../../../../common/widgets/app_language_picker.dart';
import '../../../../common/widgets/app_platform_modal_sheet.dart';
import '../../../../common/widgets/app_platform_switch.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../data/notifier/daily_reminder.dart';
import '../../data/repository/rewarded_video.dart';
import 'backup_account_sheet.dart';

class TrialsSettingsSheet extends ConsumerWidget {
  const TrialsSettingsSheet({
    super.key,
    required this.canOpenWarehouse,
    this.video,
  });

  final bool canOpenWarehouse;
  final RewardedVideo? video;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = context.localization;
    final reminders = ref.watch(dailyReminderProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.trialSettings,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          AppPlatformTextButton(
            icon: Icons.language,
            text: strings.language,
            onPressed: () => showAppLanguagePicker(context, ref),
          ),
          AppPlatformTextButton(
            icon: Icons.cloud_outlined,
            text: strings.trialWarehouseBackup,
            onPressed: () => showAppModalSheet<void>(
              context,
              builder: (_) => const BackupAccountSheet(),
            ),
          ),
          _toggle(
            strings.reminderSetting,
            AppPlatformSwitch(
              value: reminders.value ?? false,
              onChanged: reminders.isLoading
                  ? null
                  : (enabled) async {
                      final messenger = ScaffoldMessenger.maybeOf(context);
                      final result = await ref
                          .read(dailyReminderProvider.notifier)
                          .setEnabled(enabled);
                      if (enabled && !result && messenger?.mounted == true) {
                        messenger!.showSnackBar(
                          SnackBar(content: Text(strings.reminderDenied)),
                        );
                      }
                    },
            ),
          ),
          if (GameDiagnostics.available)
            ValueListenableBuilder<bool>(
              valueListenable: GameDiagnostics.optedIn,
              builder: (context, enabled, _) => _toggle(
                strings.shareDiagnostics,
                AppPlatformSwitch(
                  value: enabled,
                  onChanged: GameDiagnostics.setOptIn,
                ),
              ),
            ),
          if (video case final video?)
            ListenableBuilder(
              listenable: video,
              builder: (context, _) => video.privacyRequired
                  ? AppPlatformTextButton(
                      text: strings.rewardPrivacy,
                      onPressed: video.isShowing ? null : video.privacyOptions,
                    )
                  : const SizedBox.shrink(),
            ),
          if (canOpenWarehouse) ...[
            const Divider(),
            AppPlatformTextButton(
              key: const ValueKey('trial-open-warehouse'),
              icon: Icons.warehouse_outlined,
              text: strings.trialWarehouseMode,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ],
      ),
    );
  }

  Widget _toggle(String label, Widget control) => Row(
    children: [
      Expanded(child: Text(label)),
      control,
    ],
  );
}
