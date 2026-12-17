import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../data/model/career.dart';
import '../../data/model/delivery_trial.dart';
import 'career_motion.dart';
import 'career_story.dart';
import 'career_widgets.dart';
import 'trial_lessons.dart';
import 'trials_dialog.dart';
import 'trials_result_dialog.dart';

/// What the player sees and settles before a level starts.
class CareerBriefingDialog extends StatefulWidget {
  const CareerBriefingDialog({
    super.key,
    required this.career,
    required this.levelFor,
    required this.title,
    required this.best,
    required this.hint,
    required this.onChanged,
    required this.onGarage,
    required this.onPrepare,
  });

  final Career career;
  final DeliveryTrial Function(TrialVehicle) levelFor;
  final String title;
  final int best;
  final CareerDisaster? hint;
  final VoidCallback onChanged;
  final Future<void> Function() onGarage;
  final Future<void> Function() onPrepare;

  @override
  State<CareerBriefingDialog> createState() => _CareerBriefingDialogState();
}

class _CareerBriefingDialogState extends State<CareerBriefingDialog> {
  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final career = widget.career;
    final vehicle = career.vehicle;
    final level = widget.levelFor(vehicle);
    final lessons = trialLessons(context, level, includeWeather: false);
    final hint = widget.hint;
    return TrialsDialog(
      key: const ValueKey('career-briefing'),
      title: '${strings.trialLevel(level.number)} · ${widget.title}',
      subtitle: careerStageName(context, career.stage),
      icon: Icons.flag_rounded,
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: ChunkyButton(
                key: const ValueKey('career-briefing-prepare'),
                label: strings.careerPrepare,
                icon: Icons.shield_rounded,
                face: TrialsColors.creamLight,
                edge: TrialsColors.slabEdge,
                onPressed: () async {
                  await widget.onPrepare();
                  if (mounted) setState(() {});
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: ChunkyButton(
                key: const ValueKey('career-briefing-start'),
                label: strings.careerBriefingStart,
                icon: Icons.play_arrow_rounded,
                face: TrialsColors.gold,
                edge: TrialsColors.goldDeep,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ),
          ],
        ),
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(12),
        children: [
          if (lessons.isNotEmpty) ...[
            TrialLessonSummary(lessons: lessons),
            const SizedBox(height: 8),
          ],
          PopIn(
            child: Row(
              children: [
                Expanded(
                  child: _Fact(
                    icon: Icons.inventory_2_rounded,
                    label: strings.careerBriefingParcels(level.parcels.length),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Fact(
                    icon: Icons.timer_rounded,
                    label: strings.trialClock(level.seconds),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Fact(
                    icon: Icons.star_rounded,
                    label: strings.trialStars(widget.best),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          PopIn(
            index: 1,
            child: level.requiresEveryParcel
                ? _Fact(icon: Icons.star_rounded, label: strings.trialAllOnTime)
                : _Goals(goals: level.goals),
          ),
          const SizedBox(height: 10),
          PopIn(
            index: 2,
            child: _Row(
              key: const ValueKey('career-briefing-vehicle'),
              icon: vehicleIcon(vehicle),
              title: vehicleName(context, vehicle),
              note: strings.careerVehicleStats(
                (vehicle.speed * 100).round(),
                vehicle.capacity,
              ),
              action: career.garage.length > 1
                  ? ChunkyRoundButton(
                      key: const ValueKey('career-briefing-garage'),
                      icon: Icons.swap_horiz_rounded,
                      tooltip: strings.careerGarage,
                      face: TrialsColors.mint,
                      edge: TrialsColors.tealDeep,
                      size: 40,
                      onPressed: () async {
                        await widget.onGarage();
                        if (mounted) setState(() {});
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          PopIn(
            index: 3,
            child: RumourNote(
              line: hint == null ? null : hintLine(context, hint.rumoured),
            ),
          ),
          const SizedBox(height: 10),
          PopIn(
            index: 4,
            child: _Row(
              key: const ValueKey('career-briefing-insurance'),
              icon: Icons.verified_user_rounded,
              title: career.insured
                  ? strings.careerBriefingInsured
                  : strings.careerInsurance,
              note: strings.careerInsuranceBody(career.premium),
              highlight: career.insured,
              action: SizedBox(
                width: 130,
                child: ChunkyButton(
                  key: const ValueKey('career-briefing-insure'),
                  label: career.insured
                      ? strings.careerCancelInsurance
                      : strings.careerInsure,
                  icon: career.insured
                      ? Icons.close_rounded
                      : Icons.verified_user_rounded,
                  face: career.insured
                      ? TrialsColors.creamLight
                      : TrialsColors.mint,
                  edge: career.insured
                      ? TrialsColors.slabEdge
                      : TrialsColors.tealDeep,
                  onPressed: () {
                    setState(() => career.insured = !career.insured);
                    widget.onChanged();
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Raised(
    face: TrialsColors.mintLight,
    edge: TrialsColors.socketDeep,
    radius: 12,
    depth: 3,
    shadow: false,
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    child: Column(
      children: [
        Icon(icon, size: 20, color: TrialsColors.tealDeep),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: TrialsColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}

class _Goals extends StatelessWidget {
  const _Goals({required this.goals});

  final List<int> goals;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    return Row(
      children: [
        for (var star = 0; star < goals.length; star++) ...[
          if (star > 0) const SizedBox(width: 6),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              decoration: BoxDecoration(
                color: TrialsColors.ink,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i <= star; i++)
                        const Icon(
                          Icons.star_rounded,
                          size: 14,
                          color: TrialsColors.starGold,
                        ),
                    ],
                  ),
                  Text(
                    strings.careerBriefingGoal(goals[star]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: TrialsColors.cream,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.icon,
    required this.title,
    required this.note,
    this.action,
    this.highlight = false,
  });

  final IconData icon;
  final String title;
  final String note;
  final Widget? action;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Raised(
    face: highlight ? TrialsColors.goldLight : TrialsColors.mintLight,
    edge: highlight ? TrialsColors.goldDeep : TrialsColors.socketDeep,
    radius: 14,
    depth: 4,
    padding: const EdgeInsets.all(8),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
              center: Alignment(-.3, -.4),
              colors: [TrialsColors.mintLight, TrialsColors.tealDeep],
            ),
            border: Border.all(color: TrialsColors.highlight, width: 2),
          ),
          child: Icon(icon, color: TrialsColors.cream, size: 22),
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
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                note,
                style: const TextStyle(
                  color: TrialsColors.inkSoft,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        if (action case final action?) ...[const SizedBox(width: 8), action],
      ],
    ),
  );
}
