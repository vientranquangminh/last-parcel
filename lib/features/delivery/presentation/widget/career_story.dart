import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../data/model/career.dart';
import '../../data/model/delivery_trial.dart';
import 'career_motion.dart';
import 'career_widgets.dart';
import 'trials_dialog.dart';
import 'trials_result_dialog.dart';

/// The name a story character goes by.
String storySpeakerName(BuildContext context, StorySpeaker speaker) {
  final strings = context.localization;
  return switch (speaker) {
    StorySpeaker.john => strings.storyJohn,
    StorySpeaker.mai => strings.storyMai,
    StorySpeaker.tuan => strings.storyTuan,
    StorySpeaker.lan => strings.storyLan,
    StorySpeaker.radio => strings.storyRadio,
    StorySpeaker.bank => strings.storyBankName,
  };
}

/// Who a story character is to John, shown next to their name.
String storySpeakerTag(
  BuildContext context,
  StorySpeaker speaker, {
  bool married = false,
}) {
  final strings = context.localization;
  return switch (speaker) {
    StorySpeaker.john => strings.storyTagJohn,
    StorySpeaker.mai => married ? strings.storyTagMaiWife : strings.storyTagMai,
    StorySpeaker.tuan => strings.storyTagTuan,
    StorySpeaker.lan => strings.storyTagLan,
    StorySpeaker.radio => strings.storyTagRadio,
    StorySpeaker.bank => strings.storyTagBank,
  };
}

/// The rumour someone in John's life passes on before a possible disaster.
StoryLine hintLine(BuildContext context, TrialHazardKind kind) {
  final strings = context.localization;
  return switch (kind) {
    TrialHazardKind.rain => (
      speaker: StorySpeaker.mai,
      text: strings.careerHintRain,
    ),
    TrialHazardKind.flood => (
      speaker: StorySpeaker.radio,
      text: strings.careerHintFlood,
    ),
    TrialHazardKind.storm => (
      speaker: StorySpeaker.tuan,
      text: strings.careerHintStorm,
    ),
    TrialHazardKind.quake => (
      speaker: StorySpeaker.radio,
      text: strings.careerHintQuake,
    ),
    TrialHazardKind.heat => (
      speaker: StorySpeaker.mai,
      text: strings.careerHintHeat,
    ),
  };
}

/// The localized name of a vehicle.
String vehicleName(BuildContext context, TrialVehicle vehicle) {
  final strings = context.localization;
  return switch (vehicle) {
    TrialVehicle.rentedScooter => strings.careerVehicleRented,
    TrialVehicle.scooter => strings.careerVehicleScooter,
    TrialVehicle.van => strings.careerVehicleVan,
    TrialVehicle.truck => strings.careerVehicleTruck,
  };
}

/// The icon for a vehicle.
IconData vehicleIcon(TrialVehicle vehicle) => switch (vehicle) {
  TrialVehicle.rentedScooter || TrialVehicle.scooter => Icons.moped_rounded,
  TrialVehicle.van => Icons.airport_shuttle_rounded,
  TrialVehicle.truck => Icons.local_shipping_rounded,
};

/// The life goal that adds [vehicle] to John's garage, or null for the rented scooter.
LifeGoal? vehicleGoal(TrialVehicle vehicle) => switch (vehicle) {
  TrialVehicle.rentedScooter => null,
  TrialVehicle.scooter => LifeGoal.scooter,
  TrialVehicle.van => LifeGoal.van,
  TrialVehicle.truck => LifeGoal.fleet,
};

/// Plays the opening story full screen: Harbor City, John's dream and the people in his life.
Future<void> showPrologue(BuildContext context) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    opaque: true,
    transitionDuration: careerMotion(context)
        ? const Duration(milliseconds: 400)
        : Duration.zero,
    pageBuilder: (_, _, _) => const _Prologue(),
    transitionsBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  ),
);

enum _Scene { harbor, street, garage, sky }

typedef _Page = ({_Scene scene, StorySpeaker? speaker, String text, bool cast});

class _Prologue extends StatefulWidget {
  const _Prologue();

  @override
  State<_Prologue> createState() => _PrologueState();
}

class _PrologueState extends State<_Prologue> {
  int _index = 0;

  List<_Page> _pages(BuildContext context) {
    final strings = context.localization;
    return [
      (
        scene: _Scene.harbor,
        speaker: null,
        text: strings.prologueScene1,
        cast: false,
      ),
      (
        scene: _Scene.street,
        speaker: null,
        text: strings.prologueScene2,
        cast: false,
      ),
      (
        scene: _Scene.street,
        speaker: null,
        text: strings.prologueMeet,
        cast: true,
      ),
      (
        scene: _Scene.garage,
        speaker: StorySpeaker.tuan,
        text: strings.prologueTuan,
        cast: false,
      ),
      (
        scene: _Scene.street,
        speaker: StorySpeaker.mai,
        text: strings.prologueMai,
        cast: false,
      ),
      (
        scene: _Scene.street,
        speaker: StorySpeaker.john,
        text: strings.prologueJohn,
        cast: false,
      ),
      (
        scene: _Scene.sky,
        speaker: StorySpeaker.radio,
        text: strings.prologueRadio,
        cast: false,
      ),
      (
        scene: _Scene.sky,
        speaker: null,
        text: strings.prologueScene3,
        cast: false,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final pages = _pages(context);
    final page = pages[_index];
    final last = _index == pages.length - 1;
    final motion = careerMotion(context);
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        key: const ValueKey('prologue'),
        backgroundColor: TrialsColors.ink,
        body: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: motion
                  ? const Duration(milliseconds: 500)
                  : Duration.zero,
              child: SizedBox.expand(
                key: ValueKey(page.scene),
                child: CustomPaint(painter: _SceneArt(page.scene)),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        for (var i = 0; i < pages.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsetsDirectional.only(end: 5),
                            width: i == _index ? 22 : 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: i <= _index
                                  ? TrialsColors.gold
                                  : TrialsColors.creamLight.withValues(
                                      alpha: .5,
                                    ),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        const Spacer(),
                        if (!last)
                          SizedBox(
                            width: 120,
                            child: ChunkyButton(
                              key: const ValueKey('prologue-skip'),
                              label: strings.prologueSkip,
                              icon: Icons.fast_forward_rounded,
                              face: TrialsColors.creamLight,
                              edge: TrialsColors.slabEdge,
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ),
                      ],
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) => Align(
                          alignment: Alignment.bottomCenter,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.bottomCenter,
                            child: SizedBox(
                              width: box.maxWidth,
                              child: AnimatedSwitcher(
                                duration: motion
                                    ? const Duration(milliseconds: 320)
                                    : Duration.zero,
                                transitionBuilder: (child, animation) =>
                                    FadeTransition(
                                      opacity: animation,
                                      child: SlideTransition(
                                        position:
                                            Tween(
                                              begin: const Offset(0, .08),
                                              end: Offset.zero,
                                            ).animate(
                                              CurvedAnimation(
                                                parent: animation,
                                                curve: Curves.easeOutCubic,
                                              ),
                                            ),
                                        child: child,
                                      ),
                                    ),
                                child: KeyedSubtree(
                                  key: ValueKey('prologue-page-$_index'),
                                  child: page.cast
                                      ? _CastRow(title: page.text)
                                      : _PrologueText(page: page),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: SizedBox(
                        width: 200,
                        child: ChunkyButton(
                          key: const ValueKey('prologue-next'),
                          label: last
                              ? strings.prologueStart
                              : strings.prologueNext,
                          icon: last
                              ? Icons.play_arrow_rounded
                              : Icons.arrow_forward_rounded,
                          face: TrialsColors.gold,
                          edge: TrialsColors.goldDeep,
                          onPressed: () => last
                              ? Navigator.of(context).pop()
                              : setState(() => _index++),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrologueText extends StatelessWidget {
  const _PrologueText({required this.page});

  final _Page page;

  @override
  Widget build(BuildContext context) {
    final speaker = page.speaker;
    final text = Text(
      page.text,
      style: TextStyle(
        color: TrialsColors.ink,
        fontSize: speaker == null ? 17 : 16,
        fontWeight: speaker == null ? FontWeight.w800 : FontWeight.w700,
        height: 1.35,
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: Raised(
        face: TrialsColors.cream,
        edge: TrialsColors.slabEdge,
        depth: 7,
        radius: 22,
        padding: const EdgeInsets.all(14),
        child: speaker == null
            ? text
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Raised(
                    face: TrialsColors.mint,
                    edge: TrialsColors.tealDeep,
                    radius: 18,
                    depth: 4,
                    shadow: false,
                    padding: const EdgeInsets.all(3),
                    child: CareerPortrait(speaker: speaker, age: 24, size: 64),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            text: storySpeakerName(context, speaker),
                            children: [
                              TextSpan(
                                text:
                                    '  ·  ${storySpeakerTag(context, speaker)}',
                                style: const TextStyle(
                                  color: TrialsColors.goldShade,
                                  fontSize: 12,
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
                        const SizedBox(height: 4),
                        text,
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _CastRow extends StatelessWidget {
  const _CastRow({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('prologue-cast'),
    mainAxisSize: MainAxisSize.min,
    children: [
      Raised(
        face: TrialsColors.gold,
        edge: TrialsColors.goldDeep,
        radius: 14,
        depth: 4,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Text(
          title,
          style: const TextStyle(
            color: TrialsColors.ink,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          for (final (index, speaker) in const [
            StorySpeaker.john,
            StorySpeaker.mai,
            StorySpeaker.tuan,
            StorySpeaker.radio,
          ].indexed)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: PopIn(
                  index: index * 3,
                  child: CastCard(speaker: speaker, age: 24),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

/// A card that introduces one person in John's life.
class CastCard extends StatelessWidget {
  const CastCard({
    super.key,
    required this.speaker,
    required this.age,
    this.married = false,
    this.known = true,
  });

  final StorySpeaker speaker;
  final int age;
  final bool married;
  final bool known;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final (bio, quote) = switch (speaker) {
      StorySpeaker.john => (strings.castBioJohn, strings.castQuoteJohn),
      StorySpeaker.mai => (strings.castBioMai, strings.castQuoteMai),
      StorySpeaker.tuan => (strings.castBioTuan, strings.castQuoteTuan),
      StorySpeaker.lan => (strings.castBioLan, strings.castQuoteLan),
      StorySpeaker.radio => (strings.castBioRadio, strings.castQuoteRadio),
      StorySpeaker.bank => (strings.castBioBank, ''),
    };
    return Raised(
      key: ValueKey('cast-${speaker.name}'),
      face: known ? TrialsColors.cream : TrialsColors.socket,
      edge: known ? TrialsColors.slabEdge : TrialsColors.socketDeep,
      radius: 18,
      depth: 6,
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (known)
            CareerPortrait(speaker: speaker, age: age, size: 58)
          else
            const SizedBox.square(
              dimension: 58,
              child: Icon(
                Icons.help_rounded,
                size: 40,
                color: TrialsColors.inkSoft,
              ),
            ),
          const SizedBox(height: 4),
          Text(
            known ? storySpeakerName(context, speaker) : '???',
            style: const TextStyle(
              color: TrialsColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            known
                ? storySpeakerTag(context, speaker, married: married)
                : strings.castLater,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: TrialsColors.goldShade,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (known) ...[
            const SizedBox(height: 4),
            Text(
              bio,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: TrialsColors.inkSoft,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (quote.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '“$quote”',
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: TrialsColors.tealDeep,
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// The people in John's life so far; Lan is a mystery until she is born.
class CareerCastDialog extends StatelessWidget {
  const CareerCastDialog({super.key, required this.career});

  final Career career;

  @override
  Widget build(BuildContext context) {
    final married = career.goals.contains(LifeGoal.wedding);
    return TrialsDialog(
      key: const ValueKey('career-cast-dialog'),
      title: context.localization.castTitle,
      icon: Icons.groups_rounded,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final (index, speaker) in StorySpeaker.values.indexed)
              SizedBox(
                width: 140,
                child: PopIn(
                  index: index,
                  child: CastCard(
                    speaker: speaker,
                    age: career.age,
                    married: married,
                    known:
                        speaker != StorySpeaker.lan ||
                        career.goals.contains(LifeGoal.baby),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// John's vehicles with their speed and load; locked ones say which goal unlocks them.
class CareerGarageDialog extends StatelessWidget {
  const CareerGarageDialog({
    super.key,
    required this.career,
    this.onFleetChanged,
  });

  final Career career;
  final VoidCallback? onFleetChanged;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final garage = career.garage;
    return TrialsDialog(
      key: const ValueKey('career-garage'),
      title: strings.careerGarage,
      subtitle: vehicleName(context, career.vehicle),
      icon: Icons.garage_rounded,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(12),
        children: [
          for (final (index, vehicle) in TrialVehicle.values.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PopIn(
                index: index,
                child: Raised(
                  key: ValueKey('career-vehicle-${vehicle.name}'),
                  face: vehicle == career.vehicle
                      ? TrialsColors.goldLight
                      : garage.contains(vehicle)
                      ? TrialsColors.mintLight
                      : TrialsColors.socket,
                  edge: vehicle == career.vehicle
                      ? TrialsColors.goldDeep
                      : garage.contains(vehicle)
                      ? TrialsColors.tealDeep
                      : TrialsColors.socketDeep,
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      Icon(
                        vehicleIcon(vehicle),
                        size: 34,
                        color: garage.contains(vehicle)
                            ? TrialsColors.tealDeep
                            : TrialsColors.inkSoft,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              vehicleName(context, vehicle),
                              style: const TextStyle(
                                color: TrialsColors.ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              strings.careerVehicleStats(
                                (vehicle.speed * 100).round(),
                                vehicle.capacity,
                              ),
                              style: const TextStyle(
                                color: TrialsColors.inkSoft,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Expanded(
                                  child: ChunkyBar(
                                    value: vehicle.speed,
                                    height: 9,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                for (var slot = 0; slot < 4; slot++)
                                  Icon(
                                    Icons.inventory_2_rounded,
                                    size: 15,
                                    color: slot < vehicle.capacity
                                        ? TrialsColors.goldDeep
                                        : TrialsColors.socketDeep,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 128,
                        child: garage.contains(vehicle)
                            ? ChunkyButton(
                                label: vehicle == career.vehicle
                                    ? strings.careerVehicleDriving
                                    : strings.careerVehicleDrive,
                                icon: vehicle == career.vehicle
                                    ? Icons.check_rounded
                                    : Icons.key_rounded,
                                face: TrialsColors.gold,
                                edge: TrialsColors.goldDeep,
                                onPressed: vehicle == career.vehicle
                                    ? null
                                    : () => Navigator.of(context).pop(vehicle),
                              )
                            : career.repairBills.containsKey(vehicle)
                            ? Column(
                                children: [
                                  TextButton(
                                    onPressed:
                                        career.savings <
                                            career.repairBills[vehicle]!
                                        ? null
                                        : () {
                                            if (career.repairVehicle(vehicle)) {
                                              onFleetChanged?.call();
                                            }
                                          },
                                    child: Text(
                                      strings.careerRepairBill(
                                        career.repairBills[vehicle]!,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      final confirmed = await showDialog<bool>(
                                        context: context,
                                        builder: (dialog) => AlertDialog(
                                          content: Text(
                                            strings.careerSellConfirmation(
                                              vehicleName(context, vehicle),
                                              career.replacementPrice(
                                                    vehicle,
                                                  ) ~/
                                                  3,
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(dialog)
                                                      .pop(false),
                                              child: Text(
                                                MaterialLocalizations.of(dialog)
                                                    .cancelButtonLabel,
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(dialog)
                                                      .pop(true),
                                              child: Text(
                                                strings.careerSellDamaged,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (context.mounted &&
                                          confirmed == true &&
                                          career.sellDamagedVehicle(vehicle)) {
                                        onFleetChanged?.call();
                                      }
                                    },
                                    child: Text(strings.careerSellDamaged),
                                  ),
                                ],
                              )
                            : career.soldVehicles.contains(vehicle)
                            ? TextButton(
                                onPressed:
                                    career.savings <
                                        career.replacementPrice(vehicle)
                                    ? null
                                    : () {
                                        if (career.replaceVehicle(vehicle)) {
                                          onFleetChanged?.call();
                                        }
                                      },
                                child: Text(
                                  strings.careerReplaceVehicle(
                                    career.replacementPrice(vehicle),
                                  ),
                                ),
                              )
                            : Text(
                                strings.careerVehicleUnlock(
                                  lifeGoalName(context, vehicleGoal(vehicle)!),
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: TrialsColors.inkSoft,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The disaster that hit as a level begins, or the false alarm that came to nothing.
class CareerAlarmDialog extends StatelessWidget {
  const CareerAlarmDialog({
    super.key,
    required this.kind,
    required this.struck,
    required this.protected,
    this.lesson,
  });

  final TrialHazardKind kind;
  final bool struck;
  final bool protected;
  final Widget? lesson;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final face = struck ? TrialsColors.coral : TrialsColors.mint;
    final edge = struck ? TrialsColors.coralDeep : TrialsColors.tealDeep;
    return Dialog(
      key: ValueKey(struck ? 'career-strike' : 'career-spared'),
      backgroundColor: Colors.transparent,
      elevation: 0,
      constraints: const BoxConstraints(maxWidth: 420),
      child: Raised(
        face: TrialsColors.cream,
        edge: edge,
        depth: 8,
        radius: 24,
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stamp(
                      child: Shake(
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              center: const Alignment(-.3, -.4),
                              colors: [TrialsColors.creamLight, face],
                            ),
                            border: Border.all(color: edge, width: 3),
                          ),
                          child: Icon(
                            struck ? hazardIcon(kind) : Icons.wb_sunny_rounded,
                            size: 42,
                            color: edge,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      struck
                          ? strings.careerStrikeTitle(hazardName(context, kind))
                          : strings.careerSparedTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: edge,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      !struck
                          ? strings.careerSpared(hazardName(context, kind))
                          : protected
                          ? strings.careerStrikeProtected(
                              defenseName(context, kind),
                            )
                          : strings.careerStrikeBody(
                              defenseName(context, kind),
                            ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: TrialsColors.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (lesson != null) ...[const SizedBox(height: 8), lesson!],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            ChunkyButton(
              key: const ValueKey('career-alarm-go'),
              label: strings.careerStrikeGo,
              icon: Icons.play_arrow_rounded,
              face: TrialsColors.gold,
              edge: TrialsColors.goldDeep,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _SceneArt extends CustomPainter {
  const _SceneArt(this.scene);

  final _Scene scene;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint();
    final stormy = scene == _Scene.sky;
    canvas.drawRect(
      Offset.zero & size,
      paint
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: stormy
              ? const [TrialsColors.storm, TrialsColors.skyTop]
              : const [TrialsColors.skyTop, TrialsColors.skyDawn],
        ).createShader(Offset.zero & size),
    );
    paint.shader = null;
    canvas.drawCircle(
      Offset(w * .78, h * (stormy ? .22 : .3)),
      h * .12,
      paint..color = TrialsColors.goldLight,
    );
    for (final (x, y, s) in [(.18, .16, 1.0), (.55, .1, .8), (.9, .2, .7)]) {
      _cloud(
        canvas,
        Offset(w * x, h * y),
        h * .06 * s,
        stormy && x < .6 ? TrialsColors.hudBorder : TrialsColors.creamLight,
      );
    }
    switch (scene) {
      case _Scene.harbor:
        _sea(canvas, size);
        for (final (x, width) in [(.22, .26), (.62, .2)]) {
          final hull = Rect.fromLTWH(w * x, h * .6, w * width, h * .07);
          canvas.drawRRect(
            RRect.fromRectAndCorners(
              hull,
              bottomLeft: Radius.circular(h * .04),
              bottomRight: Radius.circular(h * .04),
            ),
            paint..color = TrialsColors.coralDeep,
          );
          final colors = [
            TrialsColors.gold,
            TrialsColors.tealDeep,
            TrialsColors.coral,
            TrialsColors.mint,
          ];
          final boxes = (width * 20).round();
          for (var i = 0; i < boxes; i++) {
            canvas.drawRect(
              Rect.fromLTWH(
                hull.left + hull.width * i / boxes + 2,
                hull.top - h * (.05 + (i % 2) * .05),
                hull.width / boxes - 3,
                h * .045,
              ),
              paint..color = colors[(i * 3 + (x * 10).round()) % 4],
            );
          }
        }
        _pier(canvas, size);
      case _Scene.street:
      case _Scene.garage:
        _buildings(canvas, size);
        canvas.drawRect(
          Rect.fromLTWH(0, h * .78, w, h * .22),
          paint..color = TrialsColors.hud,
        );
        for (var x = 0.0; x < w; x += w * .08) {
          canvas.drawRect(
            Rect.fromLTWH(x, h * .88, w * .04, h * .012),
            paint..color = TrialsColors.goldLight,
          );
        }
        if (scene == _Scene.garage) {
          final door = Rect.fromLTWH(w * .06, h * .44, w * .3, h * .34);
          canvas
            ..drawRect(door, paint..color = TrialsColors.inkSoft)
            ..drawRect(
              Rect.fromLTWH(door.left, door.top - h * .07, door.width, h * .07),
              paint..color = TrialsColors.coral,
            );
          for (var y = door.top + h * .03; y < door.bottom; y += h * .04) {
            canvas.drawRect(
              Rect.fromLTWH(door.left, y, door.width, h * .008),
              paint..color = TrialsColors.hud,
            );
          }
        }
        _scooter(canvas, Offset(w * .5, h * .8), h * .09);
      case _Scene.sky:
        _sea(canvas, size);
        _pier(canvas, size);
        final mast = Offset(w * .12, h * .78);
        canvas
          ..drawRect(
            Rect.fromLTWH(mast.dx, h * .45, w * .008, h * .33),
            paint..color = TrialsColors.ink,
          )
          ..drawCircle(
            Offset(mast.dx + w * .004, h * .45),
            h * .02,
            paint..color = TrialsColors.coral,
          );
        for (var ring = 1; ring <= 3; ring++) {
          canvas.drawArc(
            Rect.fromCircle(
              center: Offset(mast.dx + w * .004, h * .45),
              radius: h * .04 * ring,
            ),
            -math.pi * .8,
            math.pi * .6,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = TrialsColors.creamLight.withValues(alpha: .9 / ring),
          );
        }
    }
  }

  void _cloud(Canvas canvas, Offset at, double r, Color color) {
    final paint = Paint()..color = color;
    for (final (dx, dy, s) in [
      (-1.2, .2, .8),
      (0.0, 0.0, 1.1),
      (1.2, .25, .75),
      (.5, .35, .8),
    ]) {
      canvas.drawCircle(at + Offset(dx * r, dy * r), r * s, paint);
    }
  }

  void _sea(Canvas canvas, Size size) {
    final paint = Paint()..color = TrialsColors.sea;
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * .62, size.width, size.height * .38),
      paint,
    );
    paint.color = TrialsColors.seaDeep;
    for (var x = 0.0; x < size.width; x += size.width * .12) {
      canvas.drawArc(
        Rect.fromLTWH(
          x,
          size.height * .72,
          size.width * .06,
          size.height * .03,
        ),
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = TrialsColors.creamLight.withValues(alpha: .6),
      );
    }
  }

  void _pier(Canvas canvas, Size size) {
    final paint = Paint()..color = TrialsColors.slabEdge;
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * .84, size.width, size.height * .16),
      paint,
    );
    paint.color = TrialsColors.goldShade;
    for (var x = 0.0; x < size.width; x += size.width * .07) {
      canvas.drawRect(
        Rect.fromLTWH(
          x,
          size.height * .84,
          size.width * .006,
          size.height * .16,
        ),
        paint,
      );
    }
  }

  void _buildings(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint();
    final walls = [
      TrialsColors.coral,
      TrialsColors.goldLight,
      TrialsColors.mint,
      TrialsColors.skyDawn,
      TrialsColors.creamLight,
    ];
    var x = 0.0;
    var i = 0;
    while (x < w) {
      final width = w * (.12 + (i % 3) * .03);
      final height = h * (.3 + (i * 7 % 5) * .06);
      final wall = Rect.fromLTWH(x, h * .78 - height, width - 4, height);
      canvas
        ..drawRect(wall, paint..color = walls[i % walls.length])
        ..drawRect(
          Rect.fromLTWH(wall.left, wall.top, wall.width, h * .025),
          paint..color = TrialsColors.slabEdge,
        );
      for (
        var row = wall.top + h * .06;
        row < wall.bottom - h * .1;
        row += h * .09
      ) {
        for (
          var col = wall.left + width * .15;
          col < wall.right - width * .2;
          col += width * .3
        ) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(col, row, width * .16, h * .05),
              const Radius.circular(3),
            ),
            paint..color = TrialsColors.hud,
          );
        }
      }
      x += width;
      i++;
    }
  }

  void _scooter(Canvas canvas, Offset at, double r) {
    final paint = Paint();
    for (final dx in [-1.1, 1.1]) {
      canvas
        ..drawCircle(
          at + Offset(dx * r, 0),
          r * .45,
          paint..color = TrialsColors.ink,
        )
        ..drawCircle(
          at + Offset(dx * r, 0),
          r * .2,
          paint..color = TrialsColors.cream,
        );
    }
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: at + Offset(0, -r * .5),
            width: r * 2.4,
            height: r * .55,
          ),
          Radius.circular(r * .25),
        ),
        paint..color = TrialsColors.hairGrey,
      )
      ..drawRect(
        Rect.fromLTWH(at.dx + r * .9, at.dy - r * 1.4, r * .2, r * .9),
        paint..color = TrialsColors.hairGrey,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(at.dx - r * 1.3, at.dy - r * 1.5, r * .9, r * .8),
          Radius.circular(r * .1),
        ),
        paint..color = TrialsColors.goldDeep,
      );
  }

  @override
  bool shouldRepaint(_SceneArt oldDelegate) => oldDelegate.scene != scene;
}
