import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../data/model/career.dart';
import '../../data/model/delivery_trial.dart';
import '../../data/model/trial_campaign.dart';
import 'career_motion.dart';
import 'career_story.dart';
import 'trials_dialog.dart';
import 'trials_result_dialog.dart';

enum StorySpeaker { john, mai, tuan, lan, radio, bank }

typedef StoryLine = ({StorySpeaker speaker, String text});

/// The localized name of a life stage.
String careerStageName(BuildContext context, CareerStage stage) {
  final strings = context.localization;
  return switch (stage) {
    CareerStage.courier => strings.careerStageCourier,
    CareerStage.shop => strings.careerStageShop,
    CareerStage.carrier => strings.careerStageCarrier,
    CareerStage.crisis => strings.careerStageCrisis,
    CareerStage.company => strings.careerStageCompany,
  };
}

/// The localized name of a life goal.
String lifeGoalName(BuildContext context, LifeGoal goal) {
  final strings = context.localization;
  return switch (goal) {
    LifeGoal.scooter => strings.careerGoalScooter,
    LifeGoal.ring => strings.careerGoalRing,
    LifeGoal.wedding => strings.careerGoalWedding,
    LifeGoal.depot => strings.careerGoalDepot,
    LifeGoal.van => strings.careerGoalVan,
    LifeGoal.house => strings.careerGoalHouse,
    LifeGoal.baby => strings.careerGoalBaby,
    LifeGoal.harbor => strings.careerGoalHarbor,
    LifeGoal.fleet => strings.careerGoalFleet,
    LifeGoal.repair => strings.careerGoalRepair,
    LifeGoal.bank => strings.careerGoalBank,
    LifeGoal.rival => strings.careerGoalRival,
    LifeGoal.city => strings.careerGoalCity,
    LifeGoal.university => strings.careerGoalUniversity,
    LifeGoal.retire => strings.careerGoalRetire,
  };
}

/// The localized name of a disaster.
String hazardName(BuildContext context, TrialHazardKind kind) {
  final strings = context.localization;
  return switch (kind) {
    TrialHazardKind.rain => strings.careerHazardRain,
    TrialHazardKind.flood => strings.careerHazardFlood,
    TrialHazardKind.storm => strings.careerHazardStorm,
    TrialHazardKind.quake => strings.careerHazardQuake,
    TrialHazardKind.heat => strings.careerHazardHeat,
  };
}

/// The localized name of the defense against a disaster.
String defenseName(BuildContext context, TrialHazardKind kind) {
  final strings = context.localization;
  return switch (kind) {
    TrialHazardKind.rain => strings.careerDefenseRain,
    TrialHazardKind.flood => strings.careerDefenseFlood,
    TrialHazardKind.storm => strings.careerDefenseStorm,
    TrialHazardKind.quake => strings.careerDefenseQuake,
    TrialHazardKind.heat => strings.careerDefenseHeat,
  };
}

/// The icon for a disaster.
IconData hazardIcon(TrialHazardKind kind) => switch (kind) {
  TrialHazardKind.rain => Icons.water_drop_rounded,
  TrialHazardKind.flood => Icons.flood_rounded,
  TrialHazardKind.storm => Icons.thunderstorm_rounded,
  TrialHazardKind.quake => Icons.landslide_rounded,
  TrialHazardKind.heat => Icons.wb_sunny_rounded,
};

/// The line shown in a level played under [hazard].
String hazardBanner(BuildContext context, TrialHazard hazard) {
  final strings = context.localization;
  return switch (hazard.kind) {
    TrialHazardKind.rain =>
      hazard.protected
          ? strings.careerRainSafe
          : strings.careerRainBanner(hazard.soakAfter ?? 0),
    TrialHazardKind.flood => strings.careerFloodBanner,
    TrialHazardKind.storm => strings.careerStormBanner,
    TrialHazardKind.quake => strings.careerQuakeBanner,
    TrialHazardKind.heat =>
      hazard.protected ? strings.careerHeatSafe : strings.careerHeatBanner,
  };
}

/// The story lines told when [goal] is paid for.
List<StoryLine> goalStory(BuildContext context, LifeGoal goal) {
  final strings = context.localization;
  return switch (goal) {
    LifeGoal.scooter => [
      (speaker: StorySpeaker.john, text: strings.storyScooter),
    ],
    LifeGoal.ring => [(speaker: StorySpeaker.john, text: strings.storyRing)],
    LifeGoal.wedding => [
      (speaker: StorySpeaker.mai, text: strings.storyWedding),
    ],
    LifeGoal.depot => [(speaker: StorySpeaker.john, text: strings.storyDepot)],
    LifeGoal.van => [(speaker: StorySpeaker.john, text: strings.storyVan)],
    LifeGoal.house => [(speaker: StorySpeaker.mai, text: strings.storyHouse)],
    LifeGoal.baby => [(speaker: StorySpeaker.mai, text: strings.storyBaby)],
    LifeGoal.harbor => [
      (speaker: StorySpeaker.john, text: strings.storyHarbor),
    ],
    LifeGoal.fleet => [(speaker: StorySpeaker.john, text: strings.storyFleet)],
    LifeGoal.repair => [
      (speaker: StorySpeaker.john, text: strings.storyRepair),
    ],
    LifeGoal.bank => [(speaker: StorySpeaker.bank, text: strings.storyBank)],
    LifeGoal.rival => [(speaker: StorySpeaker.john, text: strings.storyRival)],
    LifeGoal.city => [(speaker: StorySpeaker.john, text: strings.storyCity)],
    LifeGoal.university => [
      (speaker: StorySpeaker.lan, text: strings.storyUniversity),
    ],
    LifeGoal.retire => [
      (speaker: StorySpeaker.john, text: strings.storyRetire1),
      (speaker: StorySpeaker.mai, text: strings.storyRetire2),
    ],
  };
}

/// Shows [lines] one after another in a story card.
Future<void> showStory(
  BuildContext context,
  List<StoryLine> lines, {
  required int age,
  bool married = false,
}) => showTrialsDialog<void>(
  context,
  (_) => _StoryCard(lines: lines, age: age, married: married),
);

class _StoryCard extends StatefulWidget {
  const _StoryCard({
    required this.lines,
    required this.age,
    required this.married,
  });

  final List<StoryLine> lines;
  final int age;
  final bool married;

  @override
  State<_StoryCard> createState() => _StoryCardState();
}

class _StoryCardState extends State<_StoryCard> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final line = widget.lines[_index];
    final name = storySpeakerName(context, line.speaker);
    final tag = storySpeakerTag(context, line.speaker, married: widget.married);
    final last = _index == widget.lines.length - 1;
    final motion = careerMotion(context);
    return Dialog(
      key: const ValueKey('story-card'),
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      constraints: const BoxConstraints(maxWidth: 540),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Raised(
              face: TrialsColors.cream,
              edge: TrialsColors.slabEdge,
              depth: 8,
              radius: 24,
              padding: const EdgeInsets.fromLTRB(14, 20, 14, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedSwitcher(
                    duration: motion
                        ? const Duration(milliseconds: 420)
                        : Duration.zero,
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: CurvedAnimation(
                        parent: animation,
                        curve: Curves.elasticOut,
                      ),
                      child: child,
                    ),
                    child: Raised(
                      key: ValueKey('story-portrait-$_index'),
                      face: TrialsColors.mint,
                      edge: TrialsColors.tealDeep,
                      radius: 20,
                      depth: 5,
                      shadow: false,
                      padding: const EdgeInsets.all(4),
                      child: CareerPortrait(
                        speaker: line.speaker,
                        age: widget.age,
                        size: 74,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Typewriter(
                          key: ValueKey('story-line-$_index'),
                          text: line.text,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            for (var i = 0; i < widget.lines.length; i++)
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                margin: const EdgeInsetsDirectional.only(
                                  end: 4,
                                ),
                                width: i == _index ? 18 : 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: i <= _index
                                      ? TrialsColors.goldDeep
                                      : TrialsColors.socket,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            const Spacer(),
                            SizedBox(
                              width: 160,
                              child: ChunkyButton(
                                key: const ValueKey('story-continue'),
                                label: strings.storyContinue,
                                icon: last
                                    ? Icons.check_rounded
                                    : Icons.arrow_forward_rounded,
                                face: TrialsColors.gold,
                                edge: TrialsColors.goldDeep,
                                onPressed: () => last
                                    ? Navigator.of(context).pop()
                                    : setState(() => _index++),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          PositionedDirectional(
            start: 104,
            top: 0,
            child: AnimatedSwitcher(
              duration: motion
                  ? const Duration(milliseconds: 360)
                  : Duration.zero,
              transitionBuilder: (child, animation) => ScaleTransition(
                scale: CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutBack,
                ),
                child: child,
              ),
              child: Raised(
                key: ValueKey('story-name-$_index'),
                face: TrialsColors.gold,
                edge: TrialsColors.goldDeep,
                radius: 12,
                depth: 4,
                shadow: false,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 3,
                ),
                child: Text.rich(
                  TextSpan(
                    text: name,
                    children: [
                      if (tag.isNotEmpty)
                        TextSpan(
                          text: '  ·  $tag',
                          style: const TextStyle(
                            color: TrialsColors.goldShade,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                  style: const TextStyle(
                    color: TrialsColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Typewriter extends StatelessWidget {
  const _Typewriter({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      color: TrialsColors.ink,
      fontSize: 15,
      fontWeight: FontWeight.w700,
    );
    if (!careerMotion(context)) return Text(text, style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: text.length.toDouble()),
      duration: Duration(milliseconds: (text.length * 22).clamp(200, 1600)),
      builder: (context, shown, _) {
        final cut = shown.round();
        return Text.rich(
          TextSpan(
            children: [
              TextSpan(text: text.substring(0, cut)),
              TextSpan(
                text: text.substring(cut),
                style: const TextStyle(color: Colors.transparent),
              ),
            ],
          ),
          style: style,
        );
      },
    );
  }
}

/// A drawn portrait of a story character; John's hair greys with [age].
class CareerPortrait extends StatelessWidget {
  const CareerPortrait({
    super.key,
    required this.speaker,
    required this.age,
    this.size = 56,
  });

  final StorySpeaker speaker;
  final int age;
  final double size;

  @override
  Widget build(BuildContext context) => switch (speaker) {
    StorySpeaker.radio || StorySpeaker.bank => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: TrialsColors.mint,
        shape: BoxShape.circle,
        border: Border.all(color: TrialsColors.tealDeep, width: 3),
      ),
      child: Icon(
        speaker == StorySpeaker.radio
            ? Icons.radio_rounded
            : Icons.account_balance_rounded,
        color: TrialsColors.tealDeep,
        size: size * .5,
      ),
    ),
    _ => CustomPaint(
      size: Size.square(size),
      painter: _FacePainter(speaker, age),
    ),
  };
}

class _FacePainter extends CustomPainter {
  const _FacePainter(this.speaker, this.age);

  final StorySpeaker speaker;
  final int age;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final paint = Paint();
    canvas
      ..drawCircle(c, r, paint..color = TrialsColors.mint)
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    final hair = switch (speaker) {
      StorySpeaker.john =>
        age >= 43
            ? TrialsColors.hairGrey
            : age >= 38
            ? TrialsColors.hairSalt
            : TrialsColors.hair,
      _ => TrialsColors.hair,
    };
    final shirt = switch (speaker) {
      StorySpeaker.john => TrialsColors.tealDeep,
      StorySpeaker.mai => TrialsColors.coral,
      StorySpeaker.tuan => TrialsColors.hud,
      _ => TrialsColors.gold,
    };
    canvas.drawOval(
      Rect.fromCenter(
        center: c + Offset(0, r * .95),
        width: r * 1.7,
        height: r * 1.1,
      ),
      paint..color = shirt,
    );
    if (speaker != StorySpeaker.john && speaker != StorySpeaker.tuan) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: c + Offset(0, r * .05),
            width: r * 1.18,
            height: speaker == StorySpeaker.mai ? r * 1.35 : r * .95,
          ),
          Radius.circular(r * .5),
        ),
        paint..color = hair,
      );
    }
    canvas.drawCircle(
      c + Offset(0, -r * .08),
      r * .48,
      paint..color = TrialsColors.skin,
    );
    if (speaker == StorySpeaker.john && age < 32) {
      canvas
        ..drawArc(
          Rect.fromCircle(center: c + Offset(0, -r * .26), radius: r * .5),
          math.pi,
          math.pi,
          true,
          paint..color = TrialsColors.tealDeep,
        )
        ..drawRect(
          Rect.fromLTWH(c.dx - r * .05, c.dy - r * .3, r * .62, r * .1),
          paint,
        );
    } else {
      canvas.drawArc(
        Rect.fromCircle(center: c + Offset(0, -r * .2), radius: r * .5),
        math.pi * 1.05,
        math.pi * .9,
        true,
        paint..color = hair,
      );
    }
    if (speaker == StorySpeaker.lan) {
      for (final side in [-1.0, 1.0]) {
        canvas.drawCircle(
          c + Offset(side * r * .55, -r * .05),
          r * .16,
          paint..color = hair,
        );
      }
    }
    paint.color = TrialsColors.ink;
    for (final side in [-1.0, 1.0]) {
      canvas.drawCircle(c + Offset(side * r * .17, -r * .08), r * .05, paint);
    }
    if (speaker == StorySpeaker.tuan) {
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: c + Offset(0, r * .05),
              width: r * .42,
              height: r * .1,
            ),
            Radius.circular(r * .05),
          ),
          Paint()..color = hair,
        )
        ..drawRect(
          Rect.fromLTWH(c.dx - r * .5, c.dy - r * .42, r, r * .1),
          Paint()..color = TrialsColors.coral,
        );
    }
    canvas
      ..drawArc(
        Rect.fromCenter(
          center: c + Offset(0, r * .06),
          width: r * .3,
          height: r * .2,
        ),
        .2,
        math.pi - .4,
        false,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .05
          ..strokeCap = StrokeCap.round,
      )
      ..restore()
      ..drawCircle(
        c,
        r - 1.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = TrialsColors.slabEdge,
      );
  }

  @override
  bool shouldRepaint(_FacePainter oldDelegate) =>
      oldDelegate.speaker != speaker || oldDelegate.age != age;
}

/// The profile, wallet and shortcuts above the career map.
class CareerHeader extends StatelessWidget {
  const CareerHeader({
    super.key,
    required this.career,
    required this.hint,
    required this.onGoals,
    required this.onPrepare,
    required this.onGarage,
    required this.onCast,
    required this.onShop,
    required this.onSettings,
  });

  final Career career;
  final CareerDisaster? hint;
  final VoidCallback onGoals;
  final VoidCallback onPrepare;
  final VoidCallback onGarage;
  final VoidCallback onCast;
  final VoidCallback onShop;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final goal = career.nextGoal;
    final progress = goal == null
        ? 1.0
        : (career.savings / goal.cost).clamp(0.0, 1.0);
    final profile = Row(
      key: const ValueKey('career-profile'),
      children: [
        Raised(
          face: TrialsColors.mint,
          edge: TrialsColors.tealDeep,
          radius: 13,
          depth: 3,
          shadow: false,
          padding: const EdgeInsets.all(2),
          child: CareerPortrait(
            speaker: StorySpeaker.john,
            age: career.age,
            size: 42,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${strings.careerAge(career.age)} · '
                '${careerStageName(context, career.stage)}',
                key: const ValueKey('career-stage'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: TrialsColors.creamLight,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                goal == null
                    ? strings.careerRetired
                    : strings.careerNextGoal(
                        '${lifeGoalName(context, goal)} · '
                        '${strings.careerCoins(goal.cost)}',
                      ),
                key: const ValueKey('career-next-goal'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: TrialsColors.mint,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (goal != null) ...[
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: ChunkyBar(value: progress),
                ),
              ],
            ],
          ),
        ),
      ],
    );
    final money = ConstrainedBox(
      key: const ValueKey('career-wallet'),
      constraints: const BoxConstraints(maxWidth: 138),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          CountUp(
            from: 0,
            value: career.savings,
            builder: (context, shown) => _Pill(
              key: const ValueKey('career-savings'),
              icon: Icons.savings_rounded,
              label: strings.careerCoins(shown),
              face: TrialsColors.gold,
              edge: TrialsColors.goldDeep,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            ),
          ),
          if (career.debt > 0 || career.vans > 0) ...[
            const SizedBox(height: 3),
            Wrap(
              spacing: 4,
              runSpacing: 3,
              alignment: WrapAlignment.end,
              children: [
                if (career.debt > 0)
                  _Pill(
                    key: const ValueKey('career-debt'),
                    icon: Icons.account_balance_rounded,
                    label: strings.careerDebt(career.debt),
                    face: TrialsColors.coral,
                    edge: TrialsColors.coralDeep,
                  ),
                if (career.vans > 0)
                  _Pill(
                    icon: Icons.local_shipping_rounded,
                    label: '${career.vans}',
                    face: TrialsColors.mint,
                    edge: TrialsColors.tealDeep,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
    final settings = ChunkyRoundButton(
      key: const ValueKey('trial-settings'),
      icon: Icons.settings_rounded,
      tooltip: strings.trialSettings,
      face: TrialsColors.socket,
      edge: TrialsColors.socketDeep,
      onPressed: onSettings,
    );
    Widget shortcuts({bool tight = false}) => Wrap(
      key: const ValueKey('career-shortcuts'),
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: tight ? 4 : 6,
      runSpacing: 5,
      children: [
        ChunkyRoundButton(
          key: const ValueKey('career-cast'),
          size: tight ? 40 : 44,
          icon: Icons.groups_rounded,
          tooltip: strings.castTitle,
          face: TrialsColors.mint,
          edge: TrialsColors.tealDeep,
          onPressed: onCast,
        ),
        ChunkyRoundButton(
          key: const ValueKey('career-vehicle'),
          size: tight ? 40 : 44,
          icon: vehicleIcon(career.vehicle),
          tooltip:
              '${strings.careerGarage}: '
              '${vehicleName(context, career.vehicle)}',
          face: TrialsColors.mint,
          edge: TrialsColors.tealDeep,
          onPressed: onGarage,
        ),
        ChunkyRoundButton(
          key: const ValueKey('career-goals'),
          size: tight ? 40 : 44,
          icon: Icons.favorite_rounded,
          tooltip: strings.careerGoals,
          face: TrialsColors.mint,
          edge: TrialsColors.tealDeep,
          onPressed: onGoals,
        ),
        ChunkyRoundButton(
          key: const ValueKey('career-prepare'),
          size: tight ? 40 : 44,
          icon: Icons.shield_rounded,
          tooltip: strings.careerPrepare,
          face: hint == null ? TrialsColors.mint : TrialsColors.gold,
          edge: hint == null ? TrialsColors.tealDeep : TrialsColors.goldDeep,
          badge: hint != null,
          onPressed: onPrepare,
        ),
        if (!tight) settings,
        SizedBox(
          width: tight ? 106 : 112,
          height: tight ? 45 : 49,
          child: ChunkyTile(
            key: const ValueKey('career-shop'),
            face: TrialsColors.gold,
            edge: TrialsColors.goldDeep,
            depth: 5,
            onPressed: onShop,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (!tight) ...[
                  const Icon(Icons.storefront_rounded, size: 18),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                    strings.shopTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Raised(
        face: TrialsColors.hud,
        edge: TrialsColors.ink,
        depth: 5,
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 672;
            final tight = constraints.maxWidth < 365;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: profile),
                    const SizedBox(width: 12),
                    money,
                    if (tight) ...[const SizedBox(width: 6), settings],
                    if (wide) ...[const SizedBox(width: 12), shortcuts()],
                  ],
                ),
                if (!wide) ...[
                  const SizedBox(height: 6),
                  shortcuts(tight: tight),
                ],
                if (hint case final disaster?)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: PopIn(
                      key: ValueKey('career-hint-${disaster.level}'),
                      child: _RumourBanner(
                        line: hintLine(context, disaster.rumoured),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RumourBanner extends StatelessWidget {
  const _RumourBanner({required this.line});

  final StoryLine line;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const ValueKey('career-hint'),
    decoration: BoxDecoration(
      color: TrialsColors.ink.withValues(alpha: .45),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: TrialsColors.hudBorder),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          CareerPortrait(speaker: line.speaker, age: 24, size: 24),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${context.localization.careerRumour}  ',
                    style: const TextStyle(
                      color: TrialsColors.gold,
                      fontStyle: FontStyle.normal,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  TextSpan(text: '“${line.text}”'),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: TrialsColors.mint,
                fontSize: 12,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.icon,
    required this.label,
    required this.face,
    required this.edge,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
  });

  final IconData icon;
  final String label;
  final Color face;
  final Color edge;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Raised(
    face: face,
    edge: edge,
    radius: 12,
    depth: 3,
    shadow: false,
    padding: padding,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: TrialsColors.ink),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: TrialsColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The life goals of the current stage, with what each still needs.
class CareerGoalsDialog extends StatelessWidget {
  const CareerGoalsDialog({
    super.key,
    required this.career,
    required this.stars,
    required this.cleared,
  });

  final Career career;
  final int stars;
  final int cleared;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    return TrialsDialog(
      key: const ValueKey('career-goals-dialog'),
      title: strings.careerGoals,
      subtitle:
          '${careerStageName(context, career.stage)} · '
          '${strings.careerCoins(career.savings)}',
      icon: Icons.favorite_rounded,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(12),
        children: [
          for (final stage in CareerStage.values)
            if (stage == career.stage) ...[
              _StageLabel(stage: stage, state: _StageState.now),
              for (final (index, goal) in LifeGoal.of(stage).indexed)
                PopIn(
                  index: index,
                  child: _GoalRow(
                    goal: goal,
                    block: career.blockOf(goal, stars: stars, cleared: cleared),
                    stars: stars,
                    missing: goal.cost - career.savings,
                  ),
                ),
            ] else
              _StageSummary(
                stage: stage,
                done: stage.index < career.stage.index,
              ),
        ],
      ),
    );
  }
}

enum _StageState { done, now, later }

class _StageLabel extends StatelessWidget {
  const _StageLabel({required this.stage, required this.state});

  final CareerStage stage;
  final _StageState state;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6, top: 2),
    child: Row(
      children: [
        Icon(
          switch (state) {
            _StageState.done => Icons.check_circle_rounded,
            _StageState.now => Icons.flag_rounded,
            _StageState.later => Icons.lock_rounded,
          },
          size: 18,
          color: state == _StageState.later
              ? TrialsColors.socketDeep
              : TrialsColors.tealDeep,
        ),
        const SizedBox(width: 6),
        Text(
          careerStageName(context, stage),
          style: TextStyle(
            color: state == _StageState.later
                ? TrialsColors.inkSoft
                : TrialsColors.ink,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Divider(color: TrialsColors.border, thickness: 2),
        ),
      ],
    ),
  );
}

class _StageSummary extends StatelessWidget {
  const _StageSummary({required this.stage, required this.done});

  final CareerStage stage;
  final bool done;

  @override
  Widget build(BuildContext context) => Padding(
    key: ValueKey('career-stage-${stage.name}'),
    padding: const EdgeInsets.only(bottom: 8),
    child: Opacity(
      opacity: done ? .85 : .7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StageLabel(
            stage: stage,
            state: done ? _StageState.done : _StageState.later,
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final goal in LifeGoal.of(stage))
                Raised(
                  face: done ? TrialsColors.mint : TrialsColors.socket,
                  edge: done ? TrialsColors.tealDeep : TrialsColors.socketDeep,
                  radius: 10,
                  depth: 3,
                  shadow: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  child: Text(
                    done
                        ? lifeGoalName(context, goal)
                        : context.localization.careerGoalSecret,
                    style: const TextStyle(
                      color: TrialsColors.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({
    required this.goal,
    required this.block,
    required this.stars,
    required this.missing,
  });

  final LifeGoal goal;
  final GoalBlock? block;
  final int stars;
  final int missing;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final owned = block == GoalBlock.owned;
    final note = switch (block) {
      GoalBlock.owned => strings.careerBought,
      GoalBlock.order => strings.careerBlockOrder,
      GoalBlock.levels => strings.careerBlockLevels(
        TrialCampaign.lastLevel(goal.stage.index),
      ),
      GoalBlock.reputation => strings.careerBlockStars(
        Career.reputationFor(goal),
        stars,
      ),
      GoalBlock.money => strings.careerBlockMoney(missing),
      null => strings.careerCoins(goal.cost),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Raised(
        face: owned
            ? TrialsColors.mint
            : block == null
            ? TrialsColors.goldLight
            : TrialsColors.mintLight,
        edge: owned
            ? TrialsColors.tealDeep
            : block == null
            ? TrialsColors.goldDeep
            : TrialsColors.socketDeep,
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-.3, -.4),
                  colors: owned
                      ? const [TrialsColors.mintLight, TrialsColors.tealDeep]
                      : const [TrialsColors.goldLight, TrialsColors.coral],
                ),
                border: Border.all(color: TrialsColors.highlight, width: 2),
              ),
              child: Icon(
                owned ? Icons.check_rounded : Icons.favorite_rounded,
                color: TrialsColors.cream,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lifeGoalName(context, goal),
                    style: const TextStyle(
                      color: TrialsColors.ink,
                      fontSize: 15,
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
            if (owned)
              const Stamp(
                delay: .2,
                child: Icon(
                  Icons.verified_rounded,
                  color: TrialsColors.tealDeep,
                  size: 30,
                ),
              ),
            if (block == null)
              SizedBox(
                width: 140,
                child: ChunkyButton(
                  key: ValueKey('career-buy-${goal.name}'),
                  label: strings.careerPay(goal.cost),
                  icon: Icons.favorite_rounded,
                  face: TrialsColors.gold,
                  edge: TrialsColors.goldDeep,
                  onPressed: () => Navigator.of(context).pop(goal),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Defenses, insurance and vans, bought on a hunch before a disaster that may never come.
class CareerPrepareDialog extends StatefulWidget {
  const CareerPrepareDialog({
    super.key,
    required this.career,
    required this.hint,
    required this.onChanged,
  });

  final Career career;
  final CareerDisaster? hint;
  final VoidCallback onChanged;

  @override
  State<CareerPrepareDialog> createState() => _CareerPrepareDialogState();
}

class _CareerPrepareDialogState extends State<CareerPrepareDialog> {
  void _change(bool Function() action) {
    if (!action()) return;
    widget.onChanged();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final career = widget.career;
    final hint = widget.hint;
    return TrialsDialog(
      key: const ValueKey('career-prepare-dialog'),
      title: strings.careerPrepare,
      subtitle:
          '${strings.careerCoins(career.savings)} · '
          '${strings.careerUpkeep(career.upkeep)}',
      icon: Icons.shield_rounded,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(12),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: RumourNote(
              line: hint == null ? null : hintLine(context, hint.rumoured),
            ),
          ),
          for (final (index, kind) in TrialHazardKind.values.indexed)
            PopIn(
              index: index,
              child: _ShopRow(
                level: career.defenseOf(kind),
                key: ValueKey('career-defense-${kind.name}'),
                icon: hazardIcon(kind),
                title:
                    '${defenseName(context, kind)} · ${hazardName(context, kind)}',
                note: career.defenseOf(kind) == 0
                    ? strings.careerDefenseNone
                    : strings.careerDefenseLevel(
                        career.defenseOf(kind),
                        (career.protection(kind) * 100).round(),
                      ),
                action: career.defenseOf(kind) >= 2
                    ? strings.careerDefenseMax
                    : strings.careerUpgrade(career.defensePrice(kind)),
                onPressed: career.canDefend(kind)
                    ? () => _change(() => career.defend(kind))
                    : null,
              ),
            ),
          _ShopRow(
            key: const ValueKey('career-insurance'),
            icon: Icons.verified_user_rounded,
            title: strings.careerInsurance,
            note: strings.careerInsuranceBody(career.premium),
            action: career.insured
                ? strings.careerCancelInsurance
                : strings.careerInsure,
            onPressed: () => _change(() {
              career.insured = !career.insured;
              return true;
            }),
          ),
          _ShopRow(
            key: const ValueKey('career-vans'),
            icon: Icons.local_shipping_rounded,
            title: strings.careerVans(career.vans),
            note: career.stage == CareerStage.courier
                ? strings.careerVansLocked
                : strings.careerVansBody,
            action: strings.careerBuyVan(career.vanPrice),
            onPressed: career.canBuyVan ? () => _change(career.buyVan) : null,
          ),
          if (career.vans > 0)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                key: const ValueKey('career-sell-van'),
                onPressed: () => _change(career.sellVan),
                child: Text(strings.careerSellVan),
              ),
            ),
        ],
      ),
    );
  }
}

class _ShopRow extends StatelessWidget {
  const _ShopRow({
    super.key,
    required this.icon,
    required this.title,
    required this.note,
    required this.action,
    required this.onPressed,
    this.level = 0,
  });

  final IconData icon;
  final String title;
  final String note;
  final String action;
  final VoidCallback? onPressed;
  final int level;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Raised(
      face: TrialsColors.mintLight,
      edge: TrialsColors.socketDeep,
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-.3, -.4),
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
                if (level > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Row(
                      children: [
                        for (var i = 0; i < 2; i++)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 3),
                            child: i < level
                                ? Stamp(
                                    key: ValueKey('shield-$i-$level'),
                                    child: const Icon(
                                      Icons.shield_rounded,
                                      size: 16,
                                      color: TrialsColors.tealDeep,
                                    ),
                                  )
                                : const Icon(
                                    Icons.shield_outlined,
                                    size: 16,
                                    color: TrialsColors.socketDeep,
                                  ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 132,
            child: ChunkyButton(
              label: action,
              icon: Icons.add_rounded,
              face: TrialsColors.gold,
              edge: TrialsColors.goldDeep,
              onPressed: onPressed,
            ),
          ),
        ],
      ),
    ),
  );
}

/// What a disaster cost, with the offer to get part of it back.
class CareerAftermathDialog extends StatefulWidget {
  const CareerAftermathDialog({
    super.key,
    required this.loss,
    required this.age,
    required this.rewardLabel,
    required this.onReward,
  });

  final CareerLoss loss;
  final int age;
  final String? rewardLabel;
  final Future<int?> Function()? onReward;

  @override
  State<CareerAftermathDialog> createState() => _CareerAftermathDialogState();
}

class _CareerAftermathDialogState extends State<CareerAftermathDialog> {
  int? _refunded;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final loss = widget.loss;
    final ready = loss.defended > 0;
    var row = 0;
    Widget line(String label, int amount) => PopIn(
      index: ++row,
      from: const Offset(.3, 0),
      scale: .9,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: TrialsColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            CountUp(
              from: 0,
              value: amount.abs(),
              builder: (context, shown) => Text(
                amount > 0 ? '-$shown' : '+$shown',
                style: TextStyle(
                  color: amount > 0
                      ? TrialsColors.coralDeep
                      : TrialsColors.tealDeep,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    Widget note(String text, Color color, {Key? key}) => PopIn(
      index: ++row,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          text,
          key: key,
          style: TextStyle(color: color, fontWeight: FontWeight.w900),
        ),
      ),
    );
    return TrialsDialog(
      key: const ValueKey('career-aftermath'),
      title: strings.careerAftermathTitle(hazardName(context, loss.kind)),
      icon: hazardIcon(loss.kind),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(12),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Shake(
                child: Raised(
                  face: ready ? TrialsColors.mint : TrialsColors.coral,
                  edge: ready ? TrialsColors.tealDeep : TrialsColors.coralDeep,
                  radius: 16,
                  depth: 4,
                  shadow: false,
                  padding: const EdgeInsets.all(3),
                  child: CareerPortrait(
                    speaker: ready ? StorySpeaker.john : StorySpeaker.mai,
                    age: widget.age,
                    size: 52,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Raised(
                  face: TrialsColors.creamLight,
                  edge: TrialsColors.border,
                  depth: 3,
                  radius: 14,
                  shadow: false,
                  child: Text(
                    ready
                        ? strings.storyAftermathReady
                        : strings.storyAftermathHurt,
                    style: const TextStyle(
                      color: TrialsColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Raised(
            face: TrialsColors.cream,
            edge: TrialsColors.slabEdge,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                line(strings.careerLossExposure, loss.exposure),
                if (loss.defended > 0)
                  line(strings.careerLossDefended, -loss.defended),
                if (loss.insured > 0)
                  line(strings.careerLossInsured, -loss.insured),
                if (loss.performance != 0)
                  line(strings.careerLossPerformance, loss.performance),
                const Divider(color: TrialsColors.border, thickness: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        strings.careerLossTotal,
                        style: const TextStyle(
                          color: TrialsColors.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Stamp(
                      delay: .5,
                      child: Raised(
                        face: TrialsColors.coral,
                        edge: TrialsColors.coralDeep,
                        radius: 10,
                        depth: 3,
                        shadow: false,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        child: Text(
                          loss.total > 0 ? '-${loss.total}' : '+${-loss.total}',
                          style: const TextStyle(
                            color: TrialsColors.cream,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (loss.vansLost > 0)
            note(strings.careerLossVans(loss.vansLost), TrialsColors.coralDeep),
          if (loss.borrowed > 0)
            note(
              strings.careerLossBorrowed(loss.borrowed),
              TrialsColors.coralDeep,
              key: const ValueKey('career-borrowed'),
            ),
          if (loss.recoveryLevels > 0)
            note(
              strings.careerRecoveryOffer(loss.recoveryLevels),
              TrialsColors.tealDeep,
            ),
          const SizedBox(height: 10),
          if (_refunded case final amount?)
            Stamp(
              child: Text(
                strings.careerRefunded(amount),
                key: const ValueKey('career-refunded'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: TrialsColors.tealDeep,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            )
          else if (widget.onReward case final reward?
              when loss.total > 1 && widget.rewardLabel != null)
            ChunkyButton(
              key: const ValueKey('career-refund'),
              label: widget.rewardLabel!,
              icon: Icons.play_circle_rounded,
              face: TrialsColors.mint,
              edge: TrialsColors.tealDeep,
              onPressed: () async {
                if (_busy) return;
                _busy = true;
                final amount = await reward();
                _busy = false;
                if (mounted && amount != null) {
                  setState(() => _refunded = amount);
                }
              },
            ),
          const SizedBox(height: 8),
          ChunkyButton(
            key: const ValueKey('career-aftermath-close'),
            label: strings.storyContinue,
            icon: Icons.check_rounded,
            face: TrialsColors.gold,
            edge: TrialsColors.goldDeep,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

/// The payout of a cleared level inside the result popup.
class CareerPayoutPanel extends StatefulWidget {
  const CareerPayoutPanel({
    super.key,
    required this.payout,
    required this.rewardLabel,
    required this.onReward,
  });

  final CareerPayout payout;
  final String? rewardLabel;
  final Future<int?> Function()? onReward;

  @override
  State<CareerPayoutPanel> createState() => _CareerPayoutPanelState();
}

class _CareerPayoutPanelState extends State<CareerPayoutPanel> {
  int? _boost;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final payout = widget.payout;
    final notes = [
      if (payout.replay) strings.careerReplayPay,
      if (payout.recovery) strings.careerRecoveryPay,
      if (payout.business > 0)
        '${strings.careerPayBusiness} +${payout.business}',
      if (payout.upkeep > 0) '${strings.careerPayUpkeep} -${payout.upkeep}',
      if (payout.repaid > 0) '${strings.careerPayDebt} -${payout.repaid}',
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Stamp(
            delay: .4,
            child: Raised(
              face: TrialsColors.gold,
              edge: TrialsColors.goldDeep,
              radius: 12,
              depth: 4,
              shadow: false,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.savings_rounded,
                    size: 16,
                    color: TrialsColors.ink,
                  ),
                  const SizedBox(width: 4),
                  CountUp(
                    from: 0,
                    value: payout.net + (_boost ?? 0),
                    builder: (context, shown) => Text(
                      strings.careerPayout(shown),
                      key: const ValueKey('career-payout'),
                      style: const TextStyle(
                        color: TrialsColors.ink,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _boost != null
                  ? strings.careerBoosted(_boost!)
                  : notes.join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: TrialsColors.inkSoft,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (_boost == null &&
              widget.onReward != null &&
              widget.rewardLabel != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 170),
              child: ChunkyButton(
                key: const ValueKey('career-boost'),
                label: widget.rewardLabel!,
                icon: Icons.play_circle_rounded,
                face: TrialsColors.mint,
                edge: TrialsColors.tealDeep,
                onPressed: () async {
                  if (_busy) return;
                  _busy = true;
                  final amount = await widget.onReward!();
                  _busy = false;
                  if (mounted && amount != null) {
                    setState(() => _boost = amount);
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// A rumour quote, or a calm line when nobody expects trouble.
class RumourNote extends StatelessWidget {
  const RumourNote({super.key, required this.line});

  final StoryLine? line;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final rumour = line;
    return Raised(
      face: TrialsColors.creamLight,
      edge: TrialsColors.border,
      depth: 3,
      radius: 14,
      shadow: false,
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          if (rumour != null) ...[
            CareerPortrait(speaker: rumour.speaker, age: 24, size: 36),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              rumour == null
                  ? strings.careerPrepareCalm
                  : '“${rumour.text}”\n${strings.careerPrepareMaybe}',
              style: const TextStyle(
                color: TrialsColors.inkSoft,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
