import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../data/model/delivery_trial.dart';
import 'career_motion.dart';
import 'career_widgets.dart';
import 'trial_map.dart';
import 'trials_dialog.dart';
import 'trials_effects.dart';
import 'trials_result_dialog.dart';

typedef LessonBeat = ({IconData icon, String label});

class TrialLesson {
  const TrialLesson(
    this.topic,
    this.icon,
    this.detail,
    this.beats, {
    this.pauses = false,
    this.slow = false,
  });

  final String topic;
  final IconData icon;
  final String detail;
  final List<LessonBeat> beats;
  final bool pauses;
  final bool slow;
}

/// Explains the restrictions on the actual level, including their times and costs.
List<TrialLesson> trialLessons(
  BuildContext context,
  DeliveryTrial level, {
  bool includeWeather = true,
}) {
  final strings = context.localization;
  final steps = <TrialLesson>[];
  final drive = (
    icon: Icons.directions_bike_rounded,
    label: strings.trialLessonDrive,
  );
  final wait = (icon: Icons.timer_outlined, label: strings.trialLessonWait);
  final delivered = (
    icon: Icons.check_circle_outline,
    label: strings.trialLessonDeliver,
  );

  if ((includeWeather ? level.hazard : null) case final hazard?) {
    steps.add(
      TrialLesson(
        hazardName(context, hazard.kind),
        hazardIcon(hazard.kind),
        hazardBanner(context, hazard),
        [
          (
            icon: hazardIcon(hazard.kind),
            label: hazardName(context, hazard.kind),
          ),
          (icon: Icons.map_outlined, label: strings.trialLessonCheckMap),
          drive,
        ],
      ),
    );
  }

  void closure(TrialGate gate, {required bool bridge}) {
    if (gate.closesAt >= level.seconds) return;
    final icon = bridge ? Icons.alt_route_rounded : Icons.construction_rounded;
    final staysClosed = gate.opensAt >= level.seconds;
    final schedule = staysClosed
        ? strings.trialLessonClosedForRun(gate.closesAt)
        : bridge
        ? strings.trialPlanBridgeWindow(gate.closesAt, gate.opensAt)
        : strings.trialPlanRoadWindow(gate.closesAt, gate.opensAt);
    steps.add(
      TrialLesson(
        bridge ? strings.trialBridge : strings.trialLessonRoadworks,
        icon,
        '$schedule. ${staysClosed ? strings.trialLessonDetour : strings.trialLessonGateBody}',
        [
          if (gate.closesAt > 0)
            (
              icon: Icons.check_circle_outline,
              label: strings.trialLessonUntil(gate.closesAt),
            ),
          (
            icon: Icons.block_rounded,
            label: staysClosed
                ? strings.trialLessonDetourShort
                : strings.trialMapClosedWindow(gate.closesAt, gate.opensAt),
          ),
          if (!staysClosed)
            (
              icon: Icons.directions_bike_rounded,
              label: strings.trialLessonAt(gate.opensAt),
            ),
        ],
        pauses: true,
      ),
    );
  }

  if (level.gate case final gate?) closure(gate, bridge: level.gateIsBridge);
  if (level.parcels.any((parcel) => parcel.fragile) ||
      level.streets.any((street) => street.rough)) {
    steps.add(
      TrialLesson(
        strings.trialRoughLeg,
        Icons.warning_amber_rounded,
        strings.trialLessonRoughBody,
        [
          (icon: Icons.warning_amber_rounded, label: strings.trialRoughLeg),
          (icon: Icons.speed_rounded, label: strings.trialLessonSlower),
          (
            icon: Icons.broken_image_outlined,
            label: strings.trialLessonFragileDamage,
          ),
        ],
        slow: true,
      ),
    );
  }
  for (final gate in level.closures) {
    closure(
      gate,
      bridge: level.districtOf(gate.from) != level.districtOf(gate.to),
    );
  }
  for (final pass in level.passes) {
    steps.add(
      TrialLesson(
        strings.trialPassCoins(pass.coins),
        Icons.confirmation_number_rounded,
        strings.trialPassOptional(pass.coins),
        [
          (icon: Icons.touch_app_rounded, label: strings.trialLessonDraw),
          (icon: Icons.toll_rounded, label: strings.trialPassCoins(pass.coins)),
          drive,
        ],
      ),
    );
  }
  if (level.parcels.where((parcel) => parcel.pickupAt > 0).firstOrNull
      case final pickup?) {
    steps.add(
      TrialLesson(
        strings.trialLessonPickup,
        Icons.schedule_send_rounded,
        strings.trialLessonPickupBody(pickup.pickupAt),
        [
          (icon: Icons.warehouse_outlined, label: strings.deliveryDepot),
          (
            icon: Icons.timer_outlined,
            label: strings.trialLessonAt(pickup.pickupAt),
          ),
          (icon: Icons.inventory_2_outlined, label: strings.trialLessonReload),
        ],
      ),
    );
  }
  final load = level.vehicle.capacity;
  if (level.parcels.any((parcel) => parcel.slots > 1) ||
      level.parcels.fold(0, (sum, parcel) => sum + parcel.slots) > load) {
    steps.add(
      TrialLesson(
        strings.trialLessonCapacity,
        Icons.inventory_2_outlined,
        strings.trialLessonCapacityBody(load),
        [
          (
            icon: Icons.inventory_2_outlined,
            label: strings.trialVehicleSlots(load, load),
          ),
          (
            icon: Icons.directions_bike_rounded,
            label: strings.trialVehicleSlots(0, load),
          ),
          (icon: Icons.warehouse_outlined, label: strings.trialLessonReload),
        ],
      ),
    );
  }
  for (final parcel in level.parcels.where((parcel) => parcel.opensAt > 0)) {
    final place = trialPlaceName(context, parcel.place);
    steps.add(
      TrialLesson(
        place,
        Icons.storefront_rounded,
        strings.trialLessonWindowBody(place, parcel.opensAt, parcel.deadline),
        [
          wait,
          (
            icon: Icons.storefront_rounded,
            label: strings.trialLessonAt(parcel.opensAt),
          ),
          delivered,
        ],
        pauses: true,
      ),
    );
  }
  return steps;
}

/// The main restriction is visible before the starter button. The whole lesson
/// deck can be opened from the briefing and revisited on the planning map.
class TrialLessonSummary extends StatelessWidget {
  const TrialLessonSummary({super.key, required this.lessons});

  final List<TrialLesson> lessons;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final first = lessons.first;
    return Raised(
      key: const ValueKey('trial-lesson-summary'),
      face: TrialsColors.mintLight,
      edge: TrialsColors.tealDeep,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 3),
      depth: 3,
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            first.detail,
            style: const TextStyle(
              color: TrialsColors.ink,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          TextButton.icon(
            key: const ValueKey('trial-show-examples'),
            onPressed: TrialSoundScope.tap(
              context,
              () => unawaited(showTrialLessons(context, lessons)),
            ),
            icon: const Icon(Icons.play_circle_outline_rounded, size: 17),
            label: Text(strings.trialLessonExamples),
          ),
        ],
      ),
    );
  }
}

Future<void> showTrialLessons(
  BuildContext context,
  List<TrialLesson> lessons,
) => showTrialsDialog<void>(context, (_) => _LessonDeck(lessons: lessons));

class _LessonDeck extends StatefulWidget {
  const _LessonDeck({required this.lessons});

  final List<TrialLesson> lessons;

  @override
  State<_LessonDeck> createState() => _LessonDeckState();
}

class _LessonDeckState extends State<_LessonDeck> {
  int _page = 0;
  int _replay = 0;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final lesson = widget.lessons[_page];
    return TrialsDialog(
      title: strings.trialLessonRules,
      icon: Icons.menu_book_rounded,
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        child: Row(
          children: [
            IconButton(
              tooltip: strings.trialReplay,
              color: TrialsColors.ink,
              icon: const Icon(Icons.replay_rounded),
              onPressed: () => setState(() => _replay++),
            ),
            const Spacer(),
            IconButton(
              tooltip: strings.trialLessonPrevious,
              icon: const Icon(Icons.arrow_back_rounded),
              color: TrialsColors.ink,
              onPressed: _page == 0 ? null : () => setState(() => _page--),
            ),
            if (_page < widget.lessons.length - 1)
              IconButton(
                key: const ValueKey('trial-lesson-next'),
                tooltip: strings.trialLessonNext,
                icon: const Icon(Icons.arrow_forward_rounded),
                color: TrialsColors.ink,
                onPressed: () => setState(() => _page++),
              ),
            SizedBox(
              width: 120,
              child: ChunkyButton(
                key: const ValueKey('trial-lesson-done'),
                label: strings.trialLessonDone,
                icon: Icons.check_rounded,
                face: TrialsColors.gold,
                edge: TrialsColors.goldDeep,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              lesson.topic,
              key: const ValueKey('trial-lesson-title'),
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: TrialsColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              lesson.detail,
              style: const TextStyle(color: TrialsColors.ink),
            ),
            const SizedBox(height: 10),
            TweenAnimationBuilder<double>(
              key: ValueKey('lesson-$_page-$_replay'),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 2300),
              tween: Tween(begin: 0, end: 1),
              builder: (context, time, _) {
                final position = lesson.pauses
                    ? time < .38
                          ? time / .76
                          : time < .68
                          ? .5
                          : .5 + (time - .68) / .64
                    : lesson.slow
                    ? time * .72
                    : time;
                return Column(
                  children: [
                    SizedBox(
                      height: 32,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Center(
                            child: Container(
                              height: 8,
                              decoration: BoxDecoration(
                                color: TrialsColors.road,
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                          Align(
                            alignment: AlignmentDirectional(
                              position * 2 - 1,
                              0,
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: TrialsColors.goldLight,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: TrialsColors.goldDeep,
                                ),
                              ),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(
                                  Icons.directions_bike_rounded,
                                  size: 18,
                                  color: TrialsColors.ink,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (index, beat) in lesson.beats.indexed) ...[
                          if (index > 0) const SizedBox(width: 5),
                          Expanded(
                            child: _Beat(
                              beat: beat,
                              revealed: time * lesson.beats.length >= index,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Beat extends StatelessWidget {
  const _Beat({required this.beat, required this.revealed});

  final LessonBeat beat;
  final bool revealed;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: revealed ? 1 : .44,
    duration: const Duration(milliseconds: 160),
    child: Raised(
      face: !revealed
          ? TrialsColors.creamLight
          : beat.icon == Icons.block_rounded ||
                beat.icon == Icons.broken_image_outlined
          ? const Color(0xffffded0)
          : TrialsColors.mint,
      edge: TrialsColors.tealDeep,
      shadow: false,
      depth: 3,
      radius: 10,
      padding: const EdgeInsets.all(6),
      child: Column(
        children: [
          Icon(beat.icon, size: 22, color: TrialsColors.ink),
          const SizedBox(height: 3),
          Text(
            beat.label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: TrialsColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}
