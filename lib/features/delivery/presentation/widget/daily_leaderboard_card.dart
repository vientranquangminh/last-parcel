import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/widgets/app_circular_progress_indicator.dart';
import '../../../../common/widgets/app_platform_icon_button.dart';
import '../../../../common/widgets/app_platform_modal_sheet.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../../../common/widgets/app_platform_text_input_dialog.dart';
import '../../data/model/daily_leaderboard.dart';
import '../../data/notifier/daily_challenge_notifier.dart';
import '../../data/repository/daily_leaderboard_repository.dart';
import 'backup_account_sheet.dart';

/// The shared top scores of one daily challenge and the player's rank.
class DailyLeaderboardCard extends ConsumerStatefulWidget {
  const DailyLeaderboardCard({super.key, required this.day});

  final String day;

  @override
  ConsumerState<DailyLeaderboardCard> createState() =>
      _DailyLeaderboardCardState();
}

class _DailyLeaderboardCardState extends ConsumerState<DailyLeaderboardCard> {
  bool _renaming = false;

  /// Asks for a public name and saves it on the player's account and entry.
  Future<void> _rename(DailyLeaderboard board) async {
    final strings = context.localization;
    final name = await showAppTextInputDialog(
      context,
      title: strings.leaderboardNameTitle,
      confirmText: strings.leaderboardNameSave,
      cancelText: MaterialLocalizations.of(context).cancelButtonLabel,
      initialText: board.name,
      hintText: strings.leaderboardCourier(courierCode(board.me ?? '')),
    );
    final repository = ref.read(dailyLeaderboardRepositoryProvider);
    if (name == null || repository == null || !mounted) return;
    setState(() => _renaming = true);
    try {
      await repository.rename(widget.day, name);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(strings.leaderboardOffline)));
      }
    }
    if (!mounted) return;
    setState(() => _renaming = false);
    ref.invalidate(dailyLeaderboardProvider(widget.day));
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final board = ref.watch(dailyLeaderboardProvider(widget.day));
    if (board case AsyncData(value: null)) return const SizedBox.shrink();
    final players = board.value?.players;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.emoji_events_rounded, size: 18.r, color: colors.primary),
            SizedBox(width: 6.w),
            Expanded(
              child: Text(
                players == null
                    ? strings.leaderboardTitle
                    : '${strings.leaderboardTitle} · '
                          '${strings.leaderboardPlayers(players)}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colors.onSurface,
                ),
              ),
            ),
            AppPlatformIconButton(
              icon: Icons.refresh_rounded,
              compact: true,
              size: 18,
              tooltip: strings.leaderboardRefresh,
              onPressed: () =>
                  ref.invalidate(dailyLeaderboardProvider(widget.day)),
            ),
          ],
        ),
        switch (board) {
          AsyncData(value: final value?) => _buildBoard(context, value),
          AsyncError() => Text(
            strings.leaderboardOffline,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
          ),
          _ => Padding(
            padding: EdgeInsets.symmetric(vertical: 6.h),
            child: Center(
              child: SizedBox.square(
                dimension: 18.r,
                child: AppCircularProgressIndicator(color: colors.primary),
              ),
            ),
          ),
        },
      ],
    );
  }

  /// Lists the top couriers, the player's own rank and the account action.
  Widget _buildBoard(BuildContext context, DailyLeaderboard board) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final me = board.me;
    String nameOf(LeaderboardEntry entry) => entry.name.isNotEmpty
        ? entry.name
        : strings.leaderboardCourier(entry.code);
    final myName = board.name.isNotEmpty
        ? board.name
        : strings.leaderboardCourier(courierCode(me ?? ''));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (board.top.isEmpty)
          Text(strings.leaderboardEmpty, style: theme.textTheme.bodySmall),
        for (final entry in board.top)
          _row(
            context,
            rank:
                board.top.indexWhere((other) => other.score == entry.score) + 1,
            name: entry.id == me
                ? strings.leaderboardMe(nameOf(entry))
                : nameOf(entry),
            score: entry.score,
            mine: entry.id == me,
          ),
        if (!board.meInTop && board.rank != null && board.score != null) ...[
          Divider(height: 8.h),
          _row(
            context,
            rank: board.rank!,
            name: strings.leaderboardMe(myName),
            score: board.score!,
            mine: true,
          ),
        ],
        if (me == null)
          AppPlatformTextButton(
            icon: Icons.person_add_alt_1_rounded,
            text: strings.leaderboardSignIn,
            onPressed: () => showAppModalSheet<void>(
              context,
              builder: (_) => const BackupAccountSheet(),
            ),
          )
        else
          AppPlatformTextButton(
            icon: Icons.edit_rounded,
            text: strings.leaderboardNameAs(myName),
            onPressed: _renaming ? null : () => _rename(board),
          ),
      ],
    );
  }

  /// Builds one leaderboard line.
  Widget _row(
    BuildContext context, {
    required int rank,
    required String name,
    required int score,
    required bool mine,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final style =
        (mine ? theme.textTheme.labelLarge : theme.textTheme.bodyMedium)
            ?.copyWith(color: mine ? colors.primary : colors.onSurface);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 2.h),
      child: Row(
        children: [
          SizedBox(
            width: 36.w,
            child: Text('#$rank', style: style),
          ),
          Expanded(
            child: Text(name, style: style, overflow: TextOverflow.ellipsis),
          ),
          Text(context.localization.leaderboardScore(score), style: style),
        ],
      ),
    );
  }
}
