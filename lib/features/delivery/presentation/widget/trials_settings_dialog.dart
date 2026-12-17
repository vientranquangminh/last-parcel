import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_language.dart';
import '../../../../common/utils/game_diagnostics.dart';
import '../../../../common/widgets/app_platform_switch.dart';
import '../../data/notifier/daily_reminder.dart';
import '../../data/repository/cosmetic_store.dart';
import '../../data/repository/rewarded_video.dart';
import 'backup_account_sheet.dart';
import 'trials_dialog.dart';
import 'trials_effects.dart';

enum TrialsSettingsAction { warehouse, guide, courierLook, shop }

class TrialsSettingsDialog extends ConsumerWidget {
  const TrialsSettingsDialog({
    super.key,
    required this.canOpenWarehouse,
    this.canReplayGuide = false,
    this.musicEnabled,
    this.onMusicChanged,
    this.effectsEnabled,
    this.onEffectsChanged,
    this.video,
    this.courierLook,
  });

  final bool canOpenWarehouse;
  final bool canReplayGuide;
  final ValueListenable<bool>? musicEnabled;
  final ValueChanged<bool>? onMusicChanged;
  final ValueListenable<bool>? effectsEnabled;
  final ValueChanged<bool>? onEffectsChanged;
  final RewardedVideo? video;
  final CourierLook? courierLook;

  Future<void> _chooseLanguage(BuildContext context, WidgetRef ref) async {
    final current = Localizations.localeOf(context);
    final locale = await showTrialsDialog<Locale>(
      context,
      (context) => TrialsDialog(
        title: context.localization.language,
        icon: Icons.language_rounded,
        child: _SettingList(
          children: [
            for (final MapEntry(key: code, value: name)
                in AppLanguage.names.entries)
              Semantics(
                selected: current.languageCode == code,
                child: _SettingTile(
                  icon: Icons.translate_rounded,
                  title: name,
                  trailing: current.languageCode == code
                      ? const Icon(Icons.check_rounded, color: TrialsColors.ink)
                      : null,
                  onTap: () => Navigator.of(context).pop(Locale(code)),
                ),
              ),
          ],
        ),
      ),
    );
    if (context.mounted && locale != null && locale != current) {
      await ref.read(appLanguageProvider.notifier).select(locale);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = context.localization;
    final reminders = ref.watch(dailyReminderProvider);
    final language = Localizations.localeOf(context).languageCode;
    return TrialsDialog(
      key: const ValueKey('trial-settings-dialog'),
      title: strings.trialSettings,
      icon: Icons.settings_rounded,
      child: _SettingList(
        children: [
          _SettingTile(
            icon: Icons.language_rounded,
            title: strings.language,
            value: AppLanguage.names[language],
            onTap: () => _chooseLanguage(context, ref),
          ),
          if (musicEnabled case final enabled?)
            ValueListenableBuilder(
              valueListenable: enabled,
              builder: (context, value, _) => _SettingTile(
                icon: Icons.music_note_rounded,
                title: strings.trialMusic,
                trailing: AppPlatformSwitch(
                  value: value,
                  onChanged: onMusicChanged,
                ),
              ),
            ),
          if (effectsEnabled case final enabled?)
            ValueListenableBuilder(
              valueListenable: enabled,
              builder: (context, value, _) => _SettingTile(
                icon: Icons.volume_up_outlined,
                title: strings.trialEffects,
                trailing: AppPlatformSwitch(
                  key: const ValueKey('trial-effects-switch'),
                  value: value,
                  onChanged: onEffectsChanged,
                ),
              ),
            ),
          _SettingTile(
            icon: Icons.notifications_none_rounded,
            title: strings.reminderSetting,
            trailing: AppPlatformSwitch(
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
          _SettingTile(
            icon: Icons.cloud_outlined,
            title: strings.trialWarehouseBackup,
            onTap: () => showTrialsDialog<void>(
              context,
              (_) => TrialsDialog(
                title: strings.trialWarehouseBackup,
                icon: Icons.cloud_outlined,
                child: const BackupAccountSheet(showTitle: false),
              ),
            ),
          ),
          _SettingTile(
            icon: Icons.storefront_rounded,
            title: strings.shopTitle,
            onTap: () => Navigator.of(context).pop(TrialsSettingsAction.shop),
          ),
          if (courierLook case final active?)
            _SettingTile(
              key: const ValueKey('trial-courier-looks'),
              icon: Icons.directions_bike_rounded,
              title: strings.trialCourierLooks,
              value: courierLookName(context, active),
              onTap: () =>
                  Navigator.of(context).pop(TrialsSettingsAction.courierLook),
            ),
          if (GameDiagnostics.available)
            ValueListenableBuilder<bool>(
              valueListenable: GameDiagnostics.optedIn,
              builder: (context, enabled, _) => _SettingTile(
                icon: Icons.monitor_heart_outlined,
                title: strings.shareDiagnostics,
                trailing: AppPlatformSwitch(
                  value: enabled,
                  onChanged: GameDiagnostics.setOptIn,
                ),
              ),
            ),
          if (video case final video?)
            ListenableBuilder(
              listenable: video,
              builder: (context, _) => video.privacyRequired
                  ? _SettingTile(
                      icon: Icons.privacy_tip_outlined,
                      title: strings.rewardPrivacy,
                      onTap: video.isShowing ? null : video.privacyOptions,
                    )
                  : const SizedBox.shrink(),
            ),
          if (canReplayGuide)
            _SettingTile(
              key: const ValueKey('trial-replay-guide'),
              icon: Icons.school_outlined,
              title: strings.trialGuideTitle,
              onTap: () =>
                  Navigator.of(context).pop(TrialsSettingsAction.guide),
            ),
          if (canOpenWarehouse)
            _SettingTile(
              key: const ValueKey('trial-open-warehouse'),
              icon: Icons.warehouse_outlined,
              title: strings.trialWarehouseMode,
              onTap: () =>
                  Navigator.of(context).pop(TrialsSettingsAction.warehouse),
            ),
        ],
      ),
    );
  }
}

String courierLookName(BuildContext context, CourierLook look) {
  final strings = context.localization;
  return switch (look) {
    CourierLook.standard => strings.trialStandardLook,
    CourierLook.carrot => strings.shopCarrot,
    CourierLook.frog => strings.shopFrog,
    CourierLook.toaster => strings.shopToaster,
  };
}

class CourierLooksDialog extends StatelessWidget {
  const CourierLooksDialog({
    super.key,
    required this.looks,
    required this.selected,
  });

  final List<CourierLook> looks;
  final CourierLook selected;

  @override
  Widget build(BuildContext context) {
    return TrialsDialog(
      title: context.localization.trialCourierLooks,
      icon: Icons.directions_bike_rounded,
      child: _SettingList(
        children: [
          Text(
            context.localization.trialLookStats,
            style: const TextStyle(color: TrialsColors.ink),
          ),
          for (final look in looks)
            Semantics(
              selected: selected == look,
              child: _SettingTile(
                key: ValueKey('courier-look-${look.name}'),
                icon: switch (look) {
                  CourierLook.standard => Icons.directions_bike_rounded,
                  CourierLook.carrot => Icons.eco_rounded,
                  CourierLook.frog => Icons.water_rounded,
                  CourierLook.toaster => Icons.breakfast_dining_rounded,
                },
                title: courierLookName(context, look),
                trailing: selected == look
                    ? const Icon(Icons.check_rounded, color: TrialsColors.ink)
                    : null,
                onTap: () => Navigator.of(context).pop(look),
              ),
            ),
        ],
      ),
    );
  }
}

class _SettingList extends StatelessWidget {
  const _SettingList({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final child in children)
          Padding(padding: const EdgeInsets.only(bottom: 5), child: child),
      ],
    ),
  );
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    super.key,
    required this.icon,
    required this.title,
    this.value,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Material(
      color: const Color(0xfffff9e8),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: TrialsColors.border),
      ),
      child: InkWell(
        onTap: TrialSoundScope.tap(context, onTap),
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(8, 5, 10, 5),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: TrialsColors.mint,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Icon(icon, color: TrialsColors.ink, size: 20),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: TrialsColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (value case final label?)
                      Text(
                        label,
                        style: const TextStyle(
                          color: Color(0xff486453),
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing case final control?)
                control
              else if (onTap != null)
                const Icon(
                  Icons.chevron_right_rounded,
                  color: TrialsColors.ink,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
