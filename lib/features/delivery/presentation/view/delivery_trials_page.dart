import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_theme.dart';
import '../../../../common/utils/game_diagnostics.dart';
import '../../../../navigation/route_const.dart';
import '../../../../flavor_config.dart';
import '../../data/notifier/backup_account.dart';
import '../../data/notifier/cosmetics.dart';
import '../../data/repository/cosmetic_store.dart';
import '../../data/model/career.dart';
import '../../data/model/delivery_reward.dart';
import '../../data/model/delivery_trial.dart';
import '../../data/model/trial_campaign.dart';
import '../../data/repository/rewarded_video.dart';
import '../widget/career_briefing.dart';
import '../widget/career_motion.dart';
import '../widget/career_road.dart';
import '../widget/career_story.dart';
import '../widget/career_widgets.dart';
import '../widget/trial_lessons.dart';
import '../widget/trial_map.dart';
import '../widget/trials_dialog.dart';
import '../widget/trials_effects.dart';
import '../widget/trials_result_dialog.dart';
import '../widget/trials_music.dart';
import '../widget/trials_settings_dialog.dart';
import '../widget/trials_walkthrough.dart';

class DeliveryTrialsPage extends StatefulWidget {
  const DeliveryTrialsPage({super.key});

  @override
  State<DeliveryTrialsPage> createState() => _DeliveryTrialsPageState();
}

class _DeliveryTrialsPageState extends State<DeliveryTrialsPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _keyPrefix = 'trial_stars_';
  static const _failedPrefix = 'trial_failures_';
  static const _hintPrefix = 'trial_hint_';
  static const _bestPrefix = 'trial_best_';
  static const _careerKey = 'career_v1';
  static const _effectsKey = 'trial_effects_enabled';
  static const _musicKey = 'trial_music_enabled';
  static const _guideKey = 'trial_walkthrough_done';
  static const _lookKey = 'trial_courier_look';
  static const _hintAfter = 2;
  static const _frame = Duration(milliseconds: 32);
  static const _ink = TrialsColors.ink;
  static const _light = TrialsColors.cream;
  static const _gold = TrialsColors.gold;

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  SharedPreferences? _preferences;
  Map<int, int> _records = {};
  Map<int, int> _bestTimes = {};
  TrialRun? _recordRun;
  Career _career = Career();
  final _announced = <int>{};
  int _speed = 1;
  double _clock = 0;
  double _nextTipAt = 3;
  _Tip? _tip;
  int _tipCoins = 0;
  CareerPayout? _payout;
  TrialRun? _payoutRun;
  CareerLoss? _loss;
  TrialRun? _lossRun;
  FleetSetback? _setback;
  TrialRun? _setbackRun;
  Map<int, int> _failures = {};
  Set<int> _hints = {};
  RewardedVideo? _video;
  CourierLook _savedLook = CourierLook.standard;
  Set<CourierLook> _ownedLooks = const {};
  bool _adFree = false;
  int _chapter = 0;
  TrialRun? _run;
  bool _loadError = false;
  bool _planningMap = false;
  final _music = TrialsMusic();
  final _effects = TrialsEffects();
  final _effectsEnabled = ValueNotifier<bool>(true);
  final _musicEnabled = ValueNotifier<bool>(true);
  bool _foreground = true;
  bool _interacted = false;
  TrialGuideStep? _guide;
  bool get _guideHoldsClock =>
      _guide == TrialGuideStep.tip || _guide == TrialGuideStep.wallet;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) ==
        AppLifecycleState.resumed;
    _ticker = createTicker(_tick);
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncMusic();
    final run = _run;
    if (run != null &&
        run.started &&
        !run.finished &&
        !run.paused &&
        state != AppLifecycleState.resumed) {
      _togglePause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _music.dispose();
    _effects.dispose();
    _effectsEnabled.dispose();
    _musicEnabled.dispose();
    _video?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final saved = prefs.getKeys().where((key) => key.startsWith(_keyPrefix));
      final highest = saved.fold(
        TrialCampaign.levelCount,
        (top, key) =>
            math.max(top, int.tryParse(key.substring(_keyPrefix.length)) ?? 0),
      );
      final records = {
        for (var number = 1; number <= highest; number++)
          number: (prefs.getInt('$_keyPrefix$number') ?? 0).clamp(0, 3),
      };
      final stored = prefs.getString(_careerKey);
      final career = stored == null
          ? Career(seed: DateTime.now().millisecondsSinceEpoch % 9973 + 1)
          : Career.fromJson(jsonDecode(stored) as Map<String, Object?>);
      setState(() {
        _preferences = prefs;
        _savedLook =
            CourierLook.values
                .where((look) => look.name == prefs.getString(_lookKey))
                .firstOrNull ??
            CourierLook.standard;
        _records = records;
        _failures = {
          for (final number in records.keys)
            number: prefs.getInt('$_failedPrefix$number') ?? 0,
        };
        _hints = {
          for (final number in records.keys)
            if (prefs.getBool('$_hintPrefix$number') ?? false) number,
        };
        _bestTimes = {
          for (final number in records.keys)
            number: ?prefs.getInt('$_bestPrefix$number'),
        };
        _career = career;
        _chapter = TrialCampaign.chapter(_nextLevel);
        if (records.values.every((stars) => stars == 0)) {
          _run = TrialRun(career.levelFor(1), drawRoute: true);
          _planningMap = true;
          if (prefs.getBool(_guideKey) != true) _guide = TrialGuideStep.parcel;
        }
      });
      _musicEnabled.value = prefs.getBool(_musicKey) ?? true;
      _effectsEnabled.value = prefs.getBool(_effectsKey) ?? true;
      _syncMusic();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _prepareHintVideo();
        unawaited(_tellStory());
      });
    } on Object {
      if (mounted) setState(() => _loadError = true);
    }
  }

  void _syncMusic() {
    final canPlay =
        _preferences != null && _foreground && _video?.isShowing != true;
    _effects.enabled = canPlay && _effectsEnabled.value;
    _music.update(
      playing: canPlay && _musicEnabled.value && (!kIsWeb || _interacted),
    );
  }

  void _setEffects(bool enabled) {
    _effectsEnabled.value = enabled;
    _syncMusic();
    if (enabled) _effects.play(TrialEffect.tap);
    unawaited(_saveAudioSetting(_effectsKey, enabled));
  }

  void _setMusic(bool enabled) {
    _musicEnabled.value = enabled;
    _syncMusic();
    unawaited(_saveAudioSetting(_musicKey, enabled));
  }

  Future<void> _saveAudioSetting(String key, bool enabled) async {
    try {
      if (await _preferences!.setBool(key, enabled)) return;
    } on Object {
      // Keep the selected volume preference for the rest of this session.
    }
    _saveError();
  }

  void _tick(Duration elapsed) {
    if (elapsed - _last < _frame) return;
    final delta = elapsed - _last;
    _last = elapsed;
    final run = _run!;
    if (run.planningClockStopped) return;
    final seconds = _guide == TrialGuideStep.driving
        ? math.min(delta.inMicroseconds / 1e6, _nextTipAt - _clock)
        : delta.inMicroseconds / 1e6;
    setState(() {
      final wasOut = !run.atDepot;
      run.advance(seconds * _speed);
      if (run.level.supportsDrawing && wasOut && run.atDepot) {
        _planningMap = true;
      }
      if (run.fork != null) _speed = 1;
      _tickTips(run, seconds);
    });
    if (!run.finished) {
      if (_guideHoldsClock) _ticker.stop();
      return;
    }
    _ticker.stop();
    unawaited(_save(run));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          identical(run, _run) &&
          ModalRoute.isCurrentOf(context) != false) {
        unawaited(run.stars > 0 ? _showResult(run) : _showAftermath(run));
      }
    });
  }

  int? _par(DeliveryTrial level) =>
      level.hazard == null ? TrialCampaign.drawnParSeconds(level.number) : null;

  bool _hasNext(TrialRun run) =>
      run.stars > 0 && run.level.number < _career.lastOpenLevel;

  void _openNext(TrialRun run) => _hasNext(run)
      ? unawaited(_start(run.level.number + 1, leave: true))
      : _open(null);

  /// Spawns and expires tap-to-collect tips while the vehicle is on the road.
  void _tickTips(TrialRun run, double seconds) {
    _clock += seconds;
    final tip = _tip;
    if (tip != null && _clock > tip.until) _tip = null;
    if (run.finished || run.paused || run.active == null) return;
    if (_tip == null && _clock >= _nextTipAt) {
      final seed = (run.level.number * 7919 + (_clock * 10).round() * 104_729);
      final teaching = _guide == TrialGuideStep.driving;
      if (teaching) _guide = TrialGuideStep.tip;
      _tip = _Tip(
        id: seed,
        at: teaching
            ? const Offset(.54, .70)
            : Offset(.18 + (seed % 61) / 100, .22 + (seed ~/ 61 % 50) / 100),
        coins: 1 + _career.stage.index,
        until: _clock + 2.6,
      );
      _nextTipAt = _clock + 4 + seed % 3;
    }
  }

  void _collectTip() {
    final tip = _tip;
    if (tip == null) return;
    _effects.play(TrialEffect.coin);
    setState(() {
      _tipCoins += tip.coins;
      _tip = null;
      if (_guide == TrialGuideStep.tip) _guide = TrialGuideStep.wallet;
    });
    GameDiagnostics.event('trial_tip', {'coins': tip.coins});
  }

  /// Shows the briefing for [number] and opens it when the player starts.
  Future<void> _start(int number, {bool leave = false}) async {
    final base = TrialCampaign.level(number);
    final start = await _showDialog<bool>(
      (_) => CareerBriefingDialog(
        career: _career,
        levelFor: (vehicle) => TrialCampaign.forDrawnRoute(
          TrialCampaign.forVehicle(base, vehicle),
        ),
        title: _title(context, number),
        best: _records[number] ?? 0,
        hint: _rumour,
        onChanged: () {
          setState(() {});
          unawaited(_saveCareer());
        },
        onGarage: _showGarage,
        onPrepare: _showPrepare,
      ),
    );
    if (!mounted) return;
    if (start == true) {
      _open(base);
    } else if (leave) {
      _open(null);
    }
  }

  Future<void> _showResult(TrialRun run) async {
    final action = await _showDialog<TrialResultAction>(
      (_) => TrialsResultDialog(
        level: run.level.number,
        stars: run.stars,
        seconds: run.now.ceil(),
        onTime: run.onTime,
        parcels: run.level.parcels.length,
        hasNext: _hasNext(run),
        parSeconds: _par(run.level),
        newBest: identical(_recordRun, run),
        extra: switch (_payout) {
          final payout? when identical(_payoutRun, run) => CareerPayoutPanel(
            payout: payout,
            rewardLabel: _rewardLabel(
              (payout.deliveries * Career.adBoost).round(),
              refund: false,
            ),
            onReward: () => _reward(() => _career.boostPayout(payout)),
          ),
          _ => null,
        },
      ),
    );
    if (!mounted || !identical(run, _run)) return;
    await _showAftermath(run);
    if (!mounted || !identical(run, _run)) return;
    switch (action) {
      case TrialResultAction.replay:
        _open(run.level);
      case TrialResultAction.next:
        _openNext(run);
      case null:
        break;
    }
  }

  Future<void> _save(TrialRun run) async {
    final level = run.level.number;
    final stars = run.stars;
    final previousBest = _records[level] ?? 0;
    final previousFailures = _failures[level] ?? 0;
    final failures = stars == 0 ? previousFailures + 1 : 0;
    final time = run.now.ceil();
    final previousTime = _bestTimes[level];
    final record =
        run.onTime == run.level.parcels.length &&
        (previousTime == null || time < previousTime);
    final hadMedal = _hasMedal(level);
    setState(() {
      _records[level] = math.max(stars, previousBest);
      _failures[level] = failures;
      if (record) {
        _bestTimes[level] = time;
        _recordRun = run;
      }
      _payout = _career.settle(
        number: level,
        onTime: run.onTime,
        newStars: math.max(0, stars - previousBest),
        newMedal: !hadMedal && _hasMedal(level),
        replay: previousBest > 0,
      );
      _payoutRun = run;
      _career.savings += _tipCoins;
      _loss = _career.strike(
        number: level,
        onTime: run.onTime,
        parcels: run.level.parcels.length,
      );
      _lossRun = run;
      if (stars > 0 && previousBest == 0) {
        _setback = _career.applyFleetSetback(level, run.level.vehicle);
        _setbackRun = run;
      }
    });
    unawaited(_saveCareer());
    _prepareHintVideo();
    GameDiagnostics.event('trial_finished', {
      'level': level,
      'stars': stars,
      'consecutive_failures': failures,
      'hint_revealed': _hints.contains(level).toString(),
    });
    try {
      final writes = await Future.wait([
        if (stars > previousBest)
          _preferences!.setInt('$_keyPrefix$level', stars),
        if (failures != previousFailures)
          _preferences!.setInt('$_failedPrefix$level', failures),
        if (record) _preferences!.setInt('$_bestPrefix$level', time),
      ]);
      if (writes.every((saved) => saved)) return;
    } on Object {
      // The in-session record stays visible even if the device write fails.
    }
    _saveError();
  }

  void _saveError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.localization.trialSaveError)),
    );
  }

  bool _hasMedal(int number) {
    final best = _bestTimes[number];
    final par = TrialCampaign.drawnParSeconds(number);
    return best != null && par != null && best <= par;
  }

  int get _nextLevel {
    final lastCleared = _records.entries.fold<int>(
      0,
      (last, record) => record.value > 0 ? math.max(last, record.key) : last,
    );
    return math.min(_career.lastOpenLevel, lastCleared + 1);
  }

  int get _cleared => _records.entries.fold<int>(
    0,
    (last, record) => record.value > 0 ? math.max(last, record.key) : last,
  );

  int get _totalStars =>
      _records.values.fold(0, (total, stars) => total + stars);

  CareerDisaster? get _rumour {
    final disaster = Career.hintAfter(_cleared);
    return disaster == null ||
            _career.faced.containsKey(disaster.level) ||
            _career.spared.contains(disaster.level)
        ? null
        : disaster;
  }

  bool get _married => _career.goals.contains(LifeGoal.wedding);

  String get _today {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  Future<void> _saveCareer() async {
    try {
      if (await _preferences?.setString(
            _careerKey,
            jsonEncode(_career.toJson()),
          ) !=
          false) {
        return;
      }
    } on Object {
      // The career stays in memory for this session if the write fails.
    }
    _saveError();
  }

  /// Tells the story beats John has not seen yet: the prologue and the latest rumour.
  Future<void> _tellStory() async {
    if (!mounted || ModalRoute.isCurrentOf(context) == false) return;
    if (_career.seen.add('intro')) {
      unawaited(_saveCareer());
      await showPrologue(context);
      if (!mounted) return;
    }
    final hint = _rumour;
    if (_run == null &&
        hint != null &&
        _career.seen.add('hint-${hint.level}')) {
      unawaited(_saveCareer());
      await showStory(
        context,
        [hintLine(context, hint.rumoured)],
        age: _career.age,
        married: _married,
      );
    }
  }

  /// Reveals, as level [number] begins, whether its rumoured disaster really came.
  Future<void> _announce(int number) async {
    final disaster = Career.disasterOn(number);
    if (!mounted ||
        disaster == null ||
        _career.faced.containsKey(number) ||
        _career.spared.contains(number) ||
        !_announced.add(number)) {
      return;
    }
    final kind = _career.strikeOf(disaster);
    if (kind == null && disaster.surprise) return;
    GameDiagnostics.event('career_alarm', {
      'level': number,
      'kind': kind?.name ?? 'none',
    });
    await _showDialog<void>((context) {
      final level = _run?.level;
      final lessons = kind != null && level?.number == number
          ? trialLessons(context, level!)
          : const <TrialLesson>[];
      return CareerAlarmDialog(
        kind: kind ?? disaster.rumoured,
        struck: kind != null,
        protected: kind != null && _career.defenseOf(kind) > 0,
        lesson: lessons.isEmpty ? null : TrialLessonSummary(lessons: lessons),
      );
    });
  }

  Future<void> _showGarage() async {
    final vehicle = await _showDialog<TrialVehicle>(
      (_) => StatefulBuilder(
        builder: (_, refresh) => CareerGarageDialog(
          career: _career,
          onFleetChanged: () {
            refresh(() {});
            if (mounted) setState(() {});
            unawaited(_saveCareer());
          },
        ),
      ),
    );
    if (!mounted || vehicle == null) return;
    setState(() => _career.drive = vehicle);
    GameDiagnostics.event('career_vehicle', {'vehicle': vehicle.name});
    unawaited(_saveCareer());
  }

  Future<void> _showCast() =>
      _showDialog<void>((_) => CareerCastDialog(career: _career));

  Future<void> _showGoals() async {
    final goal = await _showDialog<LifeGoal>(
      (_) => CareerGoalsDialog(
        career: _career,
        stars: _totalStars,
        cleared: _cleared,
      ),
    );
    if (!mounted || goal == null) return;
    if (!_career.buy(goal, stars: _totalStars, cleared: _cleared)) return;
    setState(() => _chapter = _career.stage.index);
    GameDiagnostics.event('career_goal', {'goal': goal.name});
    await _saveCareer();
    if (!mounted) return;
    await showStory(
      context,
      goalStory(context, goal),
      age: _career.age,
      married: _married,
    );
    if (mounted) await _tellStory();
  }

  Future<void> _showPrepare() => _showDialog<void>(
    (_) => CareerPrepareDialog(
      career: _career,
      hint: _rumour,
      onChanged: () {
        setState(() {});
        unawaited(_saveCareer());
      },
    ),
  );

  /// Grants the bonus when the ad SDK reports a completed reward.
  Future<int?> _reward(int Function() apply) async {
    final day = _today;
    final video = _video;
    if (video == null ||
        !_career.canWatchAd(day) ||
        !video.canShow(DeliveryReward.careerBoost)) {
      return null;
    }
    final done = Completer<int?>();
    void listen() {
      if (!video.isShowing && !done.isCompleted) done.complete(null);
    }

    video.addListener(listen);
    await video.show(DeliveryReward.careerBoost, () {
      if (done.isCompleted) return;
      _career.watchAd(day);
      done.complete(apply());
    });
    final amount = await done.future;
    video.removeListener(listen);
    if (mounted) setState(() {});
    if (amount != null) await _saveCareer();
    return amount;
  }

  String? _rewardLabel(int amount, {required bool refund}) {
    if (!_career.canWatchAd(_today) ||
        amount <= 0 ||
        _video?.canShow(DeliveryReward.careerBoost) != true) {
      return null;
    }
    final strings = context.localization;
    return refund
        ? strings.careerWatchRefund(amount)
        : strings.careerWatchBoost(amount);
  }

  Future<void> _showAftermath(TrialRun run) async {
    if (!mounted) return;
    final loss = _loss;
    if (loss != null && identical(_lossRun, run)) {
      _loss = null;
      await _showDialog<void>(
        (_) => CareerAftermathDialog(
          loss: loss,
          age: _career.age,
          rewardLabel: _rewardLabel(loss.total ~/ 2, refund: true),
          onReward: () => _reward(() => _career.refund(loss)),
        ),
      );
    }
    final setback = _setback;
    if (setback == null || !mounted || !identical(_setbackRun, run)) return;
    _setback = null;
    await _showDialog<void>((dialogContext) {
      final strings = dialogContext.localization;
      final canHelp =
          _career.canWatchAd(_today) &&
          _video?.canShow(DeliveryReward.careerBoost) == true;
      return StatefulBuilder(
        builder: (context, redraw) => TrialsDialog(
          title: strings.careerBreakdown,
          icon: Icons.car_repair_rounded,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  strings.careerBreakdownDetail(
                    vehicleName(context, setback.vehicle),
                    setback.towCost,
                    _career.repairBills[setback.vehicle] ?? 0,
                    vehicleName(context, _career.vehicle),
                  ),
                ),
                if (canHelp &&
                    _career.repairBills[setback.vehicle] == setback.repairCost)
                  TextButton.icon(
                    icon: const Icon(Icons.play_circle_outline),
                    label: Text(
                      strings.careerRepairReward(setback.repairCost ~/ 2),
                    ),
                    onPressed: () async {
                      await _reward(
                        () => _career.discountRepair(setback.vehicle),
                      );
                      if (context.mounted) redraw(() {});
                    },
                  ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(MaterialLocalizations.of(context).okButtonLabel),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  void _prepareHintVideo() {
    if (_video != null ||
        (!RewardedVideo.trialHintEnabled &&
            RewardedVideo.careerBannerUnit == null)) {
      return;
    }
    final video = RewardedVideo(
      placements: {
        if (RewardedVideo.trialHintEnabled) ...{
          DeliveryReward.trialHint,
          DeliveryReward.careerBoost,
        },
      },
    );
    _video = video;
    video.addListener(() {
      if (!mounted) return;
      _syncMusic();
      setState(() {});
    });
    unawaited(video.start());
  }

  Future<void> _earnHint(int number) async {
    if (!mounted || _hints.contains(number)) return;
    final day = _today;
    if (!_career.canWatchAd(day)) return;
    setState(() {
      _hints.add(number);
      _career.watchAd(day);
    });
    GameDiagnostics.event('trial_hint_revealed', {
      'level': number,
      'rewarded': 'true',
    });
    await _saveCareer();
    try {
      if (await _preferences!.setBool('$_hintPrefix$number', true)) return;
    } on Object {
      // Preserve the unlocked hint for the current session.
    }
    _saveError();
  }

  void _chooseParcel(TrialRun run, TrialParcel parcel) {
    if (!run.canChoose(parcel) ||
        (run.level.supportsDrawing && run.atDepot && !_planningMap)) {
      return;
    }
    _effects.play(TrialEffect.load);
    setState(() {
      run.choose(parcel);
      if (_guide == TrialGuideStep.parcel ||
          _guide == TrialGuideStep.dispatch) {
        _guide = run.cargo.isEmpty
            ? TrialGuideStep.parcel
            : TrialGuideStep.dispatch;
      }
    });
  }

  void _finishGuide() {
    final held = _guideHoldsClock;
    setState(() => _guide = null);
    unawaited(_saveGuide());
    final run = _run;
    if (held && run != null && run.started && !run.paused && !run.finished) {
      _startClock();
    }
  }

  Future<void> _saveGuide() async {
    try {
      if (await _preferences!.setBool(_guideKey, true)) return;
    } on Object {
      // Keep the guide dismissed for this session if local storage fails.
    }
    _saveError();
  }

  void _dispatch() {
    final run = _run!;
    final fare = run.drawnPassCost;
    if (!run.canDispatch || (fare > 0 && fare > _career.savings)) return;
    setState(() {
      run.dispatch();
      _career.savings -= fare;
      if (run.level.supportsDrawing) _planningMap = false;
      if (run.started && _guide == TrialGuideStep.dispatch) {
        _guide = TrialGuideStep.driving;
      }
    });
    if (fare > 0) unawaited(_saveCareer());
    if (run.started && !_ticker.isActive) _startClock();
  }

  void _togglePause() {
    final run = _run!;
    setState(() => run.paused = !run.paused);
    if (run.paused) {
      _ticker.stop();
    } else if (!_guideHoldsClock) {
      _startClock();
    }
  }

  void _startClock() {
    _last = Duration.zero;
    _ticker.start();
  }

  void _open(DeliveryTrial? level, {bool guide = false}) {
    if (_video?.isShowing == true) return;
    _ticker.stop();
    if (_run?.finished == true && _run?.level.number == level?.number) {
      GameDiagnostics.event('trial_retried', {'level': level!.number});
    }
    setState(() {
      _run = level == null
          ? null
          : TrialRun(
              level.supportsDrawing
                  ? TrialCampaign.forDrawnRoute(_career.levelFor(level.number))
                  : _career.levelFor(level.number),
              drawRoute: level.supportsDrawing,
            );
      _guide =
          guide ||
              (level?.number == 1 &&
                  !_records.values.any((stars) => stars > 0) &&
                  _preferences?.getBool(_guideKey) != true)
          ? TrialGuideStep.parcel
          : null;
      _speed = 1;
      _clock = 0;
      _nextTipAt = 3;
      _tip = null;
      _tipCoins = 0;
      if (level != null) _chapter = TrialCampaign.chapter(level.number);
      _planningMap = level?.supportsDrawing ?? false;
    });
    if (level == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tellStory());
    } else {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _announce(level.number),
      );
    }
  }

  Future<T?> _showDialog<T>(WidgetBuilder builder) =>
      showTrialsDialog<T>(context, builder, effects: _effects);

  Future<void> _showSettings(BuildContext context) async {
    final run = _run;
    final pause = run != null && run.started && !run.finished && !run.paused;
    if (pause) _togglePause();
    final action = await _showDialog<TrialsSettingsAction>(
      (_) => TrialsSettingsDialog(
        canOpenWarehouse: run == null,
        canReplayGuide: run == null,
        courierLook: _allowedLooks.length > 1 ? _activeLook : null,
        musicEnabled: _musicEnabled,
        onMusicChanged: _setMusic,
        effectsEnabled: _effectsEnabled,
        onEffectsChanged: _setEffects,
        video: _video,
      ),
    );
    if (!mounted || !context.mounted) return;
    if (action == TrialsSettingsAction.courierLook) {
      final choice = await _showDialog<CourierLook>(
        (_) => CourierLooksDialog(selected: _activeLook, looks: _allowedLooks),
      );
      if (!mounted || !context.mounted) return;
      if (choice != null && _allowedLooks.contains(choice)) {
        setState(() => _savedLook = choice);
        unawaited(_saveLook(choice));
      }
    }
    if (action == TrialsSettingsAction.warehouse) {
      context.go(AppRoutePath.delivery);
    } else if (action == TrialsSettingsAction.guide) {
      _open(TrialCampaign.level(1), guide: true);
    } else if (pause &&
        identical(run, _run) &&
        (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) ==
            AppLifecycleState.resumed) {
      _togglePause();
    }
  }

  List<CourierLook> get _allowedLooks => FlavorConfig.isStaging
      ? CourierLook.values
      : [CourierLook.standard, ..._ownedLooks];

  CourierLook get _activeLook =>
      _allowedLooks.contains(_savedLook) ? _savedLook : CourierLook.standard;

  Future<void> _saveLook(CourierLook look) async {
    try {
      if (await _preferences!.setString(_lookKey, look.name)) return;
    } on Object {
      // Keep the selected appearance until the app is restarted.
    }
    _saveError();
  }

  ButtonStyle get _hudButtonStyle => IconButton.styleFrom(
    foregroundColor: _light,
    minimumSize: const Size(42, 42),
    padding: const EdgeInsets.all(8),
  );

  Widget _hudControls(List<Widget> children) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xff28494e),
      border: Border.all(color: const Color(0xff58776e)),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: children),
  );

  Widget _settingsButton(BuildContext context) => IconButton(
    key: const ValueKey('trial-settings'),
    tooltip: context.localization.trialSettings,
    style: _hudButtonStyle,
    onPressed: TrialSoundScope.tap(context, () => _showSettings(context)),
    icon: const Icon(Icons.settings_rounded, size: 21),
  );

  String _title(BuildContext context, int level) {
    final strings = context.localization;
    if (level == 10) return strings.trialCanalName;
    if (level == 11) return strings.trialHillsideName;
    if (level > TrialCampaign.authoredCount) {
      return switch (TrialCampaign.contract(level)) {
        TrialContract.receiving => strings.trialDockWindowName,
        TrialContract.express => strings.trialExpressName,
        TrialContract.pairing => strings.trialCargoPairName,
      };
    }
    return switch (level) {
      1 => strings.trialFirstName,
      2 => strings.trialPairName,
      3 => strings.trialBridgeName,
      4 => strings.trialRoughName,
      5 => strings.trialHarborName,
      7 => strings.trialDockWindowName,
      8 => strings.trialExpressName,
      9 => strings.trialCargoPairName,
      _ => strings.trialRushHourName,
    };
  }

  String _hint(BuildContext context, TrialRun run) {
    final strings = context.localization;
    if (run.waitingForPickup case final pickup?) {
      return strings.trialPickupWait((pickup - run.now).ceil());
    }
    if (run.roadOpensAt case final opens?) {
      return strings.trialDrawWait((opens - run.now).ceil());
    }
    if (run.waitingFor case final stop?) {
      return run.followingDrawing
          ? strings.trialDrawReceiverWait(
              trialPlaceName(context, stop.place),
              (stop.opensAt - run.now).ceil(),
            )
          : strings.trialWaitingFor(stop.opensAt);
    }
    if (run.started) {
      if (run.queuedPickup != null) return strings.trialExpressQueued;
      if (run.followingDrawing &&
          run.cargo.isEmpty &&
          run.level.parcels.any((parcel) => run.arrivalOf(parcel) == null)) {
        return strings.trialDriveBackForCargo;
      }
      if (!run.atDepot) return strings.trialDriving;
      return strings.trialReload;
    }
    if (run.level.number == 10) return strings.trialCanalHint;
    if (run.level.number == 11) return strings.trialHillsideHint;
    if (run.level.number > TrialCampaign.authoredCount) {
      return _strategy(context, run.level.number);
    }
    return switch (run.level.number) {
      1 => run.cargo.isEmpty ? strings.trialFirstPick : strings.trialFirstGo,
      2 => strings.trialPairHint,
      3 => strings.trialBridgeHint,
      4 => strings.trialRoughHint,
      5 => strings.trialHarborHint,
      _ => _strategy(context, run.level.number),
    };
  }

  String _strategy(BuildContext context, int number) {
    final strings = context.localization;
    if (number == 10) return strings.trialCanalHint;
    if (number == 11) return strings.trialHillsideHint;
    final kind = number > TrialCampaign.authoredCount
        ? TrialCampaign.contract(number)
        : switch (number) {
            7 => TrialContract.receiving,
            8 => TrialContract.express,
            4 || 6 || 9 => TrialContract.pairing,
            _ => null,
          };
    return switch (kind) {
      TrialContract.receiving => strings.trialReceivingTip,
      TrialContract.express => strings.trialExpressTip,
      TrialContract.pairing => strings.trialPairingTip,
      null => strings.trialGeneralTip,
    };
  }

  @override
  Widget build(BuildContext context) => TrialSoundScope(
    effects: _effects,
    child: Theme(
      data: AppTheme.deliveryTheme(Theme.of(context)),
      child: Builder(
        builder: (context) {
          final strings = context.localization;
          final run = _run;
          return Listener(
            onPointerDown: kIsWeb
                ? (_) {
                    _interacted = true;
                    _syncMusic();
                  }
                : null,
            child: Stack(
              children: [
                Scaffold(
                  backgroundColor: _ink,
                  bottomNavigationBar:
                      run != null &&
                          run.started &&
                          !run.finished &&
                          _guide == null &&
                          !_adFree &&
                          _video?.canRequestBanner == true
                      ? _CareerBanner(
                          onShop: () async {
                            final pause = !run.paused;
                            if (pause) _togglePause();
                            await context.pushNamed(AppRouteName.cosmeticShop);
                            if (mounted &&
                                pause &&
                                identical(run, _run) &&
                                run.paused) {
                              _togglePause();
                            }
                          },
                        )
                      : null,
                  body: SafeArea(
                    minimum: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: _preferences == null
                        ? Center(
                            child: _loadError
                                ? Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        strings.trialStorageError,
                                        style: const TextStyle(color: _light),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          setState(() => _loadError = false);
                                          unawaited(_load());
                                        },
                                        child: Text(strings.deliveryRetry),
                                      ),
                                    ],
                                  )
                                : const CircularProgressIndicator(),
                          )
                        : run == null
                        ? _levels(context)
                        : PopScope<Object?>(
                            canPop: false,
                            onPopInvokedWithResult: (popped, _) {
                              if (!popped) _open(null);
                            },
                            child: _play(context, run),
                          ),
                  ),
                ),
                if (CosmeticStore.key.isNotEmpty)
                  _CareerPurchases(
                    onChanged: (adFree, looks) {
                      if (_adFree == adFree && setEquals(_ownedLooks, looks)) {
                        return;
                      }
                      setState(() {
                        _adFree = adFree;
                        _ownedLooks = looks;
                      });
                    },
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );

  Widget _levels(BuildContext context) {
    final strings = context.localization;
    final cleared = _records.values.where((stars) => stars > 0).length;
    final first = TrialCampaign.firstLevel(_chapter);
    final last = TrialCampaign.lastLevel(_chapter);
    final compact = MediaQuery.sizeOf(context).width < 440;
    final playNext = _career.retired || cleared < TrialCampaign.levelCount
        ? _action(
            strings.trialContinue(_nextLevel),
            key: const ValueKey('trial-continue'),
            onPressed: () => unawaited(_start(_nextLevel)),
          )
        : null;
    final chapters = [
      for (final stage in CareerStage.values) careerStageName(context, stage),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CareerHeader(
          career: _career,
          hint: _rumour,
          onGoals: () => unawaited(_showGoals()),
          onPrepare: () => unawaited(_showPrepare()),
          onGarage: () => unawaited(_showGarage()),
          onCast: () => unawaited(_showCast()),
          onShop: () =>
              unawaited(context.pushNamed<void>(AppRouteName.cosmeticShop)),
          onSettings: () => unawaited(_showSettings(context)),
        ),
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (index, label) in chapters.indexed)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: ChunkyTile(
                            key: ValueKey('trial-chapter-$index'),
                            face: _chapter == index
                                ? TrialsColors.gold
                                : index > _career.stage.index
                                ? TrialsColors.socket
                                : TrialsColors.mintLight,
                            edge: _chapter == index
                                ? TrialsColors.goldDeep
                                : index > _career.stage.index
                                ? TrialsColors.socketDeep
                                : TrialsColors.tealDeep,
                            radius: 12,
                            depth: 4,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            onPressed: () => setState(() => _chapter = index),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  index > _career.stage.index
                                      ? Icons.lock_outline
                                      : _chapter == index
                                      ? Icons.check_rounded
                                      : Icons.flag_rounded,
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (playNext != null) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: compact ? 130 : 170),
                child: playNext,
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: CareerRoad(
            key: ValueKey('trial-road-$_chapter'),
            stage: CareerStage.values[_chapter],
            stageName: chapters[_chapter],
            current: _nextLevel,
            currentTitle: _title(context, _nextLevel),
            age: _career.age,
            vehicle: _career.vehicle,
            onOpen: (number) => unawaited(_start(number)),
            stops: [
              for (var number = first; number <= last; number++)
                (
                  number: number,
                  stars: _records[number] ?? 0,
                  medal: _hasMedal(number),
                  unlocked: number <= _nextLevel || (_records[number] ?? 0) > 0,
                  faced: _career.faced[number],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _drawingToolbar(BuildContext context, TrialRun run) {
    final strings = context.localization;
    final message = run.finished
        ? strings.trialDrawTripEnded
        : !run.atDepot
        ? _hint(context, run)
        : !run.drawing
        ? strings.trialRouteAutomatic
        : run.drawingComplete
        ? strings.trialDrawReady
        : strings.trialDrawProgress(
            run.drawingOrders.length,
            run.level.parcels.length,
          );
    final hasRoads = run.editingDrawing && run.trail.isNotEmpty;
    final instruction = run.drawingComplete
        ? strings.trialDrawOneDispatch
        : run.drawingNeedsReload
        ? strings.trialDrawReload
        : hasRoads
        ? strings.trialLessonResumeDraw
        : strings.trialDrawGesture;
    final lessons = run.editingDrawing
        ? trialLessons(context, run.level)
        : const <TrialLesson>[];
    final toolStyle = IconButton.styleFrom(
      foregroundColor: _light,
      disabledForegroundColor: TrialsColors.mint.withValues(alpha: .45),
      minimumSize: const Size(44, 44),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: SizedBox(
        height: 20 + MediaQuery.textScalerOf(context).scale(42),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: TrialsColors.hud,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: TrialsColors.hudBorder),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          message,
                          key: const ValueKey('trial-draw-status'),
                          maxLines: run.editingDrawing ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _light,
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            height: 1.2,
                          ),
                        ),
                        if (run.atDepot)
                          Text(
                            !_planningMap ? strings.trialDrawIn2D : instruction,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: TrialsColors.mint,
                              fontSize: 11,
                              height: 1.2,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (lessons.isNotEmpty)
                  IconButton(
                    key: const ValueKey('trial-level-rules'),
                    tooltip: strings.trialLessonRules,
                    style: toolStyle,
                    icon: const Icon(Icons.menu_book_rounded),
                    onPressed: TrialSoundScope.tap(
                      context,
                      () => unawaited(showTrialLessons(context, lessons)),
                    ),
                  ),
                if (run.editingDrawing && _planningMap) ...[
                  IconButton(
                    key: const ValueKey('trial-draw-undo'),
                    tooltip: strings.trialDrawUndo,
                    style: toolStyle,
                    icon: const Icon(Icons.undo_rounded),
                    onPressed: TrialSoundScope.tap(
                      context,
                      hasRoads ? () => _undoDrawing(run) : null,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('trial-draw-clear'),
                    tooltip: strings.trialDrawClear,
                    style: toolStyle,
                    icon: const Icon(Icons.restart_alt_rounded),
                    onPressed: TrialSoundScope.tap(
                      context,
                      hasRoads ? () => _undoDrawing(run, all: true) : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _undoDrawing(TrialRun run, {bool all = false}) {
    setState(() {
      run.undoDrawing(all: all);
      if (_guide == TrialGuideStep.dispatch && !run.canDispatch) {
        _guide = TrialGuideStep.parcel;
      }
    });
  }

  String _gateLabel(BuildContext context, TrialRun run, TrialGate gate) {
    final strings = context.localization;
    final bridge = run.level.gateIsBridge;
    final stopped = run.planningClockStopped;
    if (run.now < gate.closesAt) {
      if (stopped) {
        return (bridge
            ? strings.trialPlanBridgeWindow
            : strings.trialPlanRoadWindow)(gate.closesAt, gate.opensAt);
      }
      return (bridge ? strings.trialBridgeCloses : strings.trialGateCloses)(
        (gate.closesAt - run.now).ceil(),
      );
    }
    if (gate.blocks(run.now)) {
      if (stopped) {
        return (bridge
            ? strings.trialDrawBridgeOpensAt
            : strings.trialDrawRoadOpensAt)(gate.opensAt);
      }
      return (bridge ? strings.trialBridgeOpens : strings.trialGateOpens)(
        (gate.opensAt - run.now).ceil(),
      );
    }
    return bridge ? strings.trialBridgeOpen : strings.trialGateOpen;
  }

  Widget _play(BuildContext context, TrialRun run) {
    final strings = context.localization;
    final gate = run.level.gate;
    final time = math.max(0, run.level.seconds - run.now.floor());
    final board = ClipRRect(
      key: const ValueKey('trial-map'),
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          TrialMap(
            run: run,
            planning: _planningMap,
            look: _activeLook,
            showDrawDemo:
                run.level.number == 1 && _guide == TrialGuideStep.parcel,
            onSelect: (parcel) => _chooseParcel(run, parcel),
            onDrawTo: (point) {
              final revision = run.routeRevision;
              final accepted = run.drawToPoint(point, softenCorner: true);
              if (revision != run.routeRevision) {
                setState(() {
                  if (_guide == TrialGuideStep.parcel && run.canDispatch) {
                    _guide = TrialGuideStep.dispatch;
                  }
                });
              }
              return accepted;
            },
          ),
          if (gate != null)
            PositionedDirectional(
              top: 8,
              start: 8,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: gate.blocks(run.now)
                        ? const Color(0xff6a332c)
                        : _ink,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Text(
                      _gateLabel(context, run, gate),
                      style: const TextStyle(
                        color: _light,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (run.level.hazard case final hazard?)
            PositionedDirectional(
              top: gate == null ? 8 : 44,
              start: 8,
              end: 60,
              child: IgnorePointer(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: PopIn(
                    from: const Offset(0, -1.2),
                    scale: .8,
                    child: Raised(
                      key: const ValueKey('trial-hazard'),
                      face: TrialsColors.coral,
                      edge: TrialsColors.coralDeep,
                      radius: 12,
                      depth: 4,
                      padding: EdgeInsets.zero,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: CustomPaint(
                          painter: HazardStripes(
                            color: TrialsColors.coralDeep.withValues(
                              alpha: .35,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Shake(
                                  child: Icon(
                                    hazardIcon(hazard.kind),
                                    color: _light,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    hazardBanner(context, hazard),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _light,
                                      fontWeight: FontWeight.w900,
                                      shadows: [
                                        Shadow(
                                          color: TrialsColors.coralDeep,
                                          offset: Offset(0, 1.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (_tip case final tip? when !run.paused && !run.finished)
            Align(
              alignment: Alignment(tip.at.dx * 2 - 1, tip.at.dy * 2 - 1),
              child: TrialGuideFocus(
                active: _guide == TrialGuideStep.tip,
                child: TipBubble(
                  key: ValueKey('trial-tip-${tip.id}'),
                  label: strings.trialTip(tip.coins),
                  onPressed: _collectTip,
                ),
              ),
            ),
          if (_tipCoins > 0)
            PositionedDirectional(
              top: 8,
              end: 8,
              child: IgnorePointer(
                child: TrialGuideFocus(
                  active: _guide == TrialGuideStep.wallet,
                  child: TipTotal(
                    key: const ValueKey('trial-tips'),
                    coins: _tipCoins,
                    label: strings.trialTips(_tipCoins),
                  ),
                ),
              ),
            ),
          if (run.started &&
              !run.finished &&
              !run.paused &&
              _guide == null &&
              run.fork == null &&
              !run.atDepot)
            PositionedDirectional(
              bottom: 10,
              end: 10,
              child: SpeedButton(
                key: const ValueKey('trial-speed'),
                speed: _speed,
                tooltip: strings.trialSpeed(_speed == 3 ? 1 : _speed + 1),
                onPressed: () => setState(() => _speed = _speed % 3 + 1),
              ),
            ),
          if (run.fork case final fork? when !run.paused)
            PositionedDirectional(
              bottom: 8,
              start: 8,
              end: 8,
              child: _RoutePrompt(
                fork: fork,
                onSelect: (route) => setState(() => run.selectRoute(route)),
              ),
            ),
          if (_guide case final step?
              when step != TrialGuideStep.driving &&
                  !run.paused &&
                  !run.finished)
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Align(
                  alignment:
                      step == TrialGuideStep.wallet ||
                          step == TrialGuideStep.parcel
                      ? Alignment.bottomCenter
                      : Alignment.topCenter,
                  child: TrialWalkthrough(
                    key: const ValueKey('trial-walkthrough'),
                    step: step,
                    onDismiss: _finishGuide,
                  ),
                ),
              ),
            ),
          if (run.paused)
            ColoredBox(
              color: _ink.withValues(alpha: .72),
              child: Center(
                child: FilledButton.icon(
                  onPressed: TrialSoundScope.tap(context, _togglePause),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(strings.trialResume),
                ),
              ),
            ),
        ],
      ),
    );
    final map = run.level.supportsDrawing
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: board),
              _drawingToolbar(context, run),
            ],
          )
        : board;
    final panel = _panel(context, run);
    final compact = MediaQuery.sizeOf(context).width < 440;
    final planTooltip = _planningMap
        ? strings.trialClosePlan
        : strings.trialOpenPlan;
    final clock = Text(
      run.planningClockStopped
          ? strings.trialDrawClockStopped(time)
          : run.started
          ? strings.trialTime(time)
          : strings.trialClock(time),
      key: const ValueKey('trial-clock'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: run.planningClockStopped ? TrialsColors.mint : _light,
        fontWeight: FontWeight.w800,
        fontSize: compact ? 12 : null,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              key: const ValueKey('trial-home'),
              tooltip: strings.trialLevels,
              onPressed: TrialSoundScope.tap(context, () => _open(null)),
              icon: const Icon(Icons.home_rounded, color: _light),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${strings.trialLevel(run.level.number)} · ${_title(context, run.level.number)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(color: _light, fontWeight: FontWeight.w900),
                  ),
                  if (compact) clock,
                ],
              ),
            ),
            if (!compact)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: run.level.supportsDrawing ? 228 : 150,
                ),
                child: clock,
              ),
            const SizedBox(width: 8),
            _hudControls([
              if (run.level.supportsDrawing)
                TextButton(
                  key: const ValueKey('trial-map-mode'),
                  style: TextButton.styleFrom(foregroundColor: _light),
                  onPressed: TrialSoundScope.tap(
                    context,
                    () => setState(() => _planningMap = !_planningMap),
                  ),
                  child: Text(
                    _planningMap
                        ? strings.trialDrawView3D
                        : strings.trialDrawView2D,
                  ),
                )
              else
                IconButton(
                  key: const ValueKey('trial-map-mode'),
                  style: _hudButtonStyle,
                  onPressed: TrialSoundScope.tap(
                    context,
                    () => setState(() => _planningMap = !_planningMap),
                  ),
                  tooltip: planTooltip,
                  icon: Text(
                    _planningMap ? '3D' : '2D',
                    style: const TextStyle(
                      color: _light,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              if (run.started && !run.finished && !run.planningClockStopped)
                IconButton(
                  tooltip: run.paused
                      ? strings.trialResume
                      : strings.trialPause,
                  style: _hudButtonStyle,
                  onPressed: TrialSoundScope.tap(
                    context,
                    _guideHoldsClock ? null : _togglePause,
                  ),
                  icon: Icon(
                    run.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    size: 21,
                  ),
                ),
              _settingsButton(context),
            ]),
          ],
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, size) {
              if (size.maxWidth >= 560) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: map),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: (size.maxWidth * .30).clamp(216, 290),
                      child: panel,
                    ),
                  ],
                );
              }
              return Column(
                children: [
                  Expanded(flex: 6, child: map),
                  const SizedBox(height: 8),
                  Expanded(flex: 5, child: panel),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _panel(BuildContext context, TrialRun run) {
    final strings = context.localization;
    final level = run.level;
    final cargo = run.cargo;
    final canEditOnMap = !level.supportsDrawing || !run.atDepot || _planningMap;
    final fare = run.atDepot ? run.drawnPassCost : 0;
    final canPay = fare == 0 || fare <= _career.savings;
    final estimates = run.drawing
        ? const <TrialParcel, TrialArrival>{}
        : run.plannedTrip.arrivals;
    final drawnOrders = run.editingDrawing
        ? run.drawingOrders.toSet()
        : const <TrialParcel>{};
    final drawnLoads = run.editingDrawing
        ? run.drawingLoads.toList()
        : const <List<TrialParcel>>[];
    final result = run.finished;
    final pending = level.parcels.where(
      (parcel) =>
          run.arrivalOf(parcel) == null &&
          (result ||
              !(run.atDepot || run.followingDrawing) ||
              !cargo.contains(parcel)) &&
          !drawnOrders.contains(parcel),
    );
    final delivered =
        level.parcels.where((parcel) => run.arrivalOf(parcel) != null).toList()
          ..sort(
            (a, b) => run.arrivalOf(b)!.time.compareTo(run.arrivalOf(a)!.time),
          );
    Widget row(TrialParcel parcel) => TrialGuideFocus(
      active: _guide == TrialGuideStep.parcel && run.canChoose(parcel),
      child: _ParcelRow(
        parcel: parcel,
        status: _parcelStatus(context, run, parcel, estimates[parcel]),
        outcome: run.arrivalOf(parcel)?.outcomeFor(parcel),
        forecastWarning:
            !run.drawing &&
            run.atDepot &&
            cargo.contains(parcel) &&
            estimates[parcel]?.onTime(parcel) != true,
        selected: cargo.contains(parcel) || drawnOrders.contains(parcel),
        canSelect: canEditOnMap && run.canChoose(parcel),
        onSelect: () => _chooseParcel(run, parcel),
        onEarlier:
            canEditOnMap &&
                run.atDepot &&
                !run.paused &&
                cargo.indexOf(parcel) > 0
            ? TrialSoundScope.tap(
                context,
                () => setState(() => run.moveEarlier(parcel)),
              )
            : null,
      ),
    );
    final hasNext = _hasNext(run);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _light,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (result && run.stars == 0)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 430),
                curve: Curves.easeOutCubic,
                child: Text(
                  strings.trialMissed,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w900, color: _ink),
                ),
                builder: (context, value, child) => Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, (value - 1) * 8),
                    child: child,
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    run.editingDrawing
                        ? strings.trialDrawTotalParcels(level.parcels.length)
                        : strings.trialOnTime(run.onTime, level.parcels.length),
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (_par(level) case final par? when _guide == null)
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 4),
                        child: _MedalChip(
                          par: par,
                          live:
                              run.now <= par &&
                              level.parcels.every(
                                (parcel) => switch (run.arrivalOf(parcel)) {
                                  final arrival? => arrival.onTime(parcel),
                                  null => run.now <= parcel.deadline,
                                },
                              ),
                        ),
                      ),
                    ),
                  ),
                if (result)
                  _StarRow(count: run.stars)
                else
                  _StarRow(
                    count: run.stars,
                    goals: level.number == 1 || level.requiresEveryParcel
                        ? null
                        : level.goals,
                  ),
              ],
            ),
            const Divider(height: 9, color: Color(0xffdbcdae)),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  if (run.editingDrawing && _guide == null)
                    _DraftLoadCard(
                      title: run.drawingComplete
                          ? strings.trialDrawLoadCount(drawnLoads.length)
                          : strings.trialDrawLoadTitle(
                              run.drawingTripNumber,
                              run.drawingLoadedSlots,
                              run.capacity,
                            ),
                      detail: run.drawingComplete
                          ? (drawnLoads.length > 1
                                ? strings.trialDrawReloadOnRoute
                                : null)
                          : run.drawingNeedsReload
                          ? strings.trialDrawLoadBlocked
                          : strings.trialDrawLoadRule,
                      needsReload: run.drawingNeedsReload,
                    ),
                  if (!result && _guide == null && !run.followingDrawing) ...[
                    Text(
                      _hint(context, run),
                      style: const TextStyle(
                        fontSize: 12,
                        color: _ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  if ((result &&
                          run.stars == 0 &&
                          (_failures[level.number] ?? 0) >= _hintAfter) ||
                      (!run.started && _hints.contains(level.number)))
                    _hintCard(context, level),
                  if (run.atDepot &&
                      level.supportsDrawing &&
                      (level.closures.isNotEmpty ||
                          level.passes.isNotEmpty)) ...[
                    _OrderSection(title: strings.trialRoadConditions),
                    for (final gate in level.closures)
                      _RoadCondition(
                        icon: Icons.construction_rounded,
                        label: strings.trialPlanRoadWindow(
                          gate.closesAt,
                          gate.opensAt,
                        ),
                      ),
                    for (final pass in level.passes)
                      _RoadCondition(
                        icon: Icons.confirmation_number_rounded,
                        label: strings.trialPassOptional(pass.coins),
                      ),
                  ],
                  for (final (index, load) in drawnLoads.indexed) ...[
                    _OrderSection(title: strings.trialDrawLeg(index + 1)),
                    for (final parcel in load) row(parcel),
                  ],
                  if (run.atDepot && cargo.isNotEmpty) ...[
                    if (_guide == null)
                      _OrderSection(title: strings.trialCurrentTrip),
                    for (final parcel in cargo) row(parcel),
                  ],
                  if (!result && run.followingDrawing && cargo.isNotEmpty) ...[
                    _OrderSection(
                      title: strings.trialDriveLoad(
                        run.loadedSlots,
                        run.capacity,
                      ),
                    ),
                    for (final parcel in cargo) row(parcel),
                  ],
                  if (pending.isNotEmpty) ...[
                    _OrderSection(
                      title: result
                          ? strings.trialUndelivered
                          : run.editingDrawing
                          ? strings.trialDrawUnplanned
                          : level.requiresEveryParcel
                          ? strings.trialAllOnTime
                          : strings.trialPending,
                    ),
                    for (final parcel in pending) row(parcel),
                  ],
                  if (delivered.isNotEmpty) ...[
                    _OrderSection(
                      title: strings.trialDeliveredGroup(delivered.length),
                    ),
                    for (final parcel in delivered) row(parcel),
                  ],
                ],
              ),
            ),
            if (result)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey('trial-retry'),
                      onPressed: TrialSoundScope.tap(
                        context,
                        _video?.isShowing == true ? null : () => _open(level),
                      ),
                      child: Text(strings.trialReplay),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: _action(
                      hasNext ? strings.trialNext : strings.trialLevels,
                      key: const ValueKey('trial-next'),
                      onPressed: _video?.isShowing == true
                          ? null
                          : () => _openNext(run),
                    ),
                  ),
                ],
              )
            else if (run.atDepot) ...[
              if (fare > 0 && !canPay)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    strings.trialPassNeedCoins(fare),
                    style: const TextStyle(
                      color: Color(0xff873b2d),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              TrialGuideFocus(
                active: _guide == TrialGuideStep.dispatch,
                child: _action(
                  run.drawing
                      ? (fare > 0
                            ? strings.trialPassDispatch(fare)
                            : strings.trialDispatch)
                      : '${strings.trialDispatch} · ${strings.trialCargo(run.capacity, run.loadedSlots)}',
                  key: const ValueKey('trial-dispatch'),
                  effect: TrialEffect.dispatch,
                  onPressed: run.canDispatch && canPay ? _dispatch : null,
                ),
              ),
            ] else if (!run.followingDrawing)
              _action(
                run.target == trialDepot
                    ? strings.trialReturning
                    : strings.trialReturn,
                key: const ValueKey('trial-return'),
                onPressed:
                    run.paused || _guide != null || run.target == trialDepot
                    ? null
                    : () => setState(run.returnToDepot),
              ),
          ],
        ),
      ),
    );
  }

  Widget _hintCard(BuildContext context, DeliveryTrial level) {
    final number = level.number;
    final strings = context.localization;
    final known = _hints.contains(number);
    final video = _video;
    final capReached = !_career.canWatchAd(_today);
    final canWatch =
        !capReached && video?.canShow(DeliveryReward.trialHint) == true;
    final firstTrip = known
        ? TrialCampaign.openingHint(level)
              .map((place) => trialPlaceName(context, place))
              .join(' → ')
        : null;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xffd9eee3),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _strategy(context, number),
            style: const TextStyle(color: _ink, fontWeight: FontWeight.w700),
          ),
          if (firstTrip != null)
            Text(
              strings.trialFirstTripHint(firstTrip),
              key: const ValueKey('trial-hint-route'),
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w900),
            )
          else
            TextButton.icon(
              key: const ValueKey('trial-reveal-hint'),
              icon: const Icon(Icons.play_circle_outline),
              label: Text(
                capReached
                    ? strings.trialHintDailyLimit
                    : canWatch
                    ? strings.trialWatchHint
                    : strings.trialHintUnavailable,
              ),
              onPressed: canWatch
                  ? () {
                      _effects.play(TrialEffect.tap);
                      unawaited(
                        video!.show(DeliveryReward.trialHint, () {
                          unawaited(_earnHint(number));
                        }),
                      );
                    }
                  : null,
            ),
          if (video?.privacyRequired == true)
            TextButton(
              onPressed: video?.isShowing == true
                  ? null
                  : () => unawaited(video!.privacyOptions()),
              child: Text(strings.rewardPrivacy),
            ),
        ],
      ),
    );
  }

  String _parcelStatus(
    BuildContext context,
    TrialRun run,
    TrialParcel parcel,
    TrialArrival? estimate,
  ) {
    final strings = context.localization;
    final arrival = run.arrivalOf(parcel);
    if (arrival != null) {
      if (arrival.soaked) return strings.careerSoaked;
      if (arrival.damaged) return strings.trialDamaged;
      if (!arrival.onTime(parcel)) {
        return strings.trialLate((arrival.time - parcel.deadline).ceil());
      }
      final delivered = strings.trialDelivered(arrival.time.ceil());
      return arrival.waited == 0
          ? delivered
          : '$delivered · ${strings.trialWaited(arrival.waited)}';
    }
    if (run.isDamaged(parcel)) return strings.trialDamaged;
    if (run.finished) return strings.trialUndelivered;
    final dry = run.dryFor(parcel);
    return [
      if (parcel.opensAt > 0)
        strings.trialReceivingWindow(parcel.opensAt, parcel.deadline)
      else
        strings.trialDue(parcel.deadline),
      if (parcel.slots > 1) strings.trialOversized(parcel.slots),
      if (parcel.fragile) strings.trialFragile,
      if (dry != null)
        dry > 0 ? strings.careerDry(dry.ceil()) : strings.careerSoaked,
      if (run.editingDrawing &&
          !run.drawingOrders.contains(parcel) &&
          !run.drawingCanFit(parcel))
        strings.trialDrawLoadLater,
      if (estimate case final estimate?)
        if (estimate.damaged)
          strings.trialPlanDamage
        else if (!estimate.onTime(parcel))
          strings.trialPlanLate(estimate.time.ceil())
        else
          strings.trialEta(estimate.time.ceil())
      else if (!run.drawing && run.atDepot && run.cargo.contains(parcel))
        strings.trialPlanMissed,
      if (parcel.pickupAt > 0 && !run.cargo.contains(parcel))
        if (run.queuedPickup == parcel)
          strings.trialExpressQueued
        else if (run.now < parcel.pickupAt)
          strings.trialPickupOpens(parcel.pickupAt)
        else
          strings.trialExpressReady,
    ].join(' · ');
  }

  Widget _action(
    String label, {
    required Key key,
    required VoidCallback? onPressed,
    TrialEffect effect = TrialEffect.tap,
  }) => ChunkyTile(
    key: key,
    effect: effect,
    onPressed: onPressed,
    face: TrialsColors.gold,
    edge: TrialsColors.goldDeep,
    radius: 22,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: const TextStyle(fontWeight: FontWeight.w900),
    ),
  );
}

class _RoutePrompt extends StatelessWidget {
  const _RoutePrompt({required this.fork, required this.onSelect});

  final TrialFork fork;
  final ValueChanged<TrialRoute> onSelect;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 450),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _DeliveryTrialsPageState._ink,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  strings.trialForkPrompt,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _DeliveryTrialsPageState._light,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Row(
                  children: [
                    for (final route in TrialRoute.values)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: FilledButton(
                            key: ValueKey('trial-route-${route.name}'),
                            onPressed: TrialSoundScope.tap(
                              context,
                              () => onSelect(route),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: route == TrialRoute.shortcut
                                  ? _DeliveryTrialsPageState._gold
                                  : const Color(0xff92dbbf),
                              foregroundColor: _DeliveryTrialsPageState._ink,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            child: Text(
                              (route == TrialRoute.shortcut
                                  ? strings.trialShortcut
                                  : strings.trialDetour)(
                                fork.secondsFor(route),
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoadCondition extends StatelessWidget {
  const _RoadCondition({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Icon(icon, size: 16, color: TrialsColors.tealDeep),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _CareerPurchases extends ConsumerWidget {
  const _CareerPurchases({required this.onChanged});
  final void Function(bool, Set<CourierLook>) onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(backupUserProvider);
    final catalog = ref.watch(cosmeticCatalogProvider).value;
    final ownCatalog = account.hasValue && account.value?.uid == catalog?.uid
        ? catalog
        : null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) {
        onChanged(ownCatalog?.owned.contains(Cosmetic.adFree) ?? false, {
          for (final product in ownCatalog?.owned ?? const <Cosmetic>{})
            ?product.look,
        });
      }
    });
    return const SizedBox.shrink();
  }
}

class _CareerBanner extends StatefulWidget {
  const _CareerBanner({required this.onShop});
  final VoidCallback onShop;

  @override
  State<_CareerBanner> createState() => _CareerBannerState();
}

class _CareerBannerState extends State<_CareerBanner> {
  BannerAd? _banner;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    final unit = RewardedVideo.careerBannerUnit;
    if (unit == null) return;
    final banner = BannerAd(
      size: AdSize.banner,
      adUnitId: unit,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _ready = true);
        },
        onAdFailedToLoad: (ad, _) {
          if (identical(ad, _banner)) _banner = null;
          unawaited(ad.dispose());
        },
      ),
    );
    _banner = banner;
    unawaited(banner.load().catchError((Object _) {}));
  }

  @override
  void dispose() {
    unawaited(_banner?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banner = _banner;
    if (!_ready || banner == null || MediaQuery.sizeOf(context).width < 365) {
      return const SizedBox.shrink();
    }
    return SafeArea(
      top: false,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(width: 320, height: 50, child: AdWidget(ad: banner)),
          IconButton(
            tooltip: context.localization.shopAdFree,
            color: TrialsColors.cream,
            onPressed: widget.onShop,
            icon: const Icon(Icons.hide_image_rounded),
          ),
        ],
      ),
    );
  }
}

class _DraftLoadCard extends StatelessWidget {
  const _DraftLoadCard({
    required this.title,
    required this.detail,
    required this.needsReload,
  });

  final String title;
  final String? detail;
  final bool needsReload;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: DecoratedBox(
      key: const ValueKey('trial-draft-load'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        color: needsReload ? const Color(0xffffdfa1) : const Color(0xffd9eee3),
        border: Border.all(
          color: needsReload
              ? const Color(0xffc68939)
              : const Color(0xff9bcfbd),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              needsReload
                  ? Icons.warehouse_rounded
                  : Icons.local_shipping_rounded,
              size: 17,
              color: TrialsColors.ink,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: TrialsColors.ink,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                  if (detail case final text?)
                    Text(
                      text,
                      style: const TextStyle(
                        color: TrialsColors.ink,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _OrderSection extends StatelessWidget {
  const _OrderSection({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(2, 6, 2, 4),
    child: Semantics(
      header: true,
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          color: Color(0xff365b55),
          fontWeight: FontWeight.w900,
        ),
      ),
    ),
  );
}

class _ParcelRow extends StatelessWidget {
  const _ParcelRow({
    required this.parcel,
    required this.status,
    required this.outcome,
    required this.selected,
    required this.forecastWarning,
    required this.canSelect,
    required this.onSelect,
    this.onEarlier,
  });

  final TrialParcel parcel;
  final String status;
  final TrialOutcome? outcome;
  final bool selected;
  final bool forecastWarning;
  final bool canSelect;
  final VoidCallback onSelect;
  final VoidCallback? onEarlier;

  @override
  Widget build(BuildContext context) {
    final (
      Color? outcomeSurface,
      IconData? outcomeIcon,
      Color outcomeColor,
    ) = switch (outcome) {
      TrialOutcome.early => (
        const Color(0xffd7eedb),
        Icons.thumb_up_rounded,
        const Color(0xff227353),
      ),
      TrialOutcome.onTime => (
        const Color(0xffd7eedb),
        Icons.check_circle_rounded,
        const Color(0xff227353),
      ),
      TrialOutcome.late => (
        const Color(0xffffdfc7),
        Icons.schedule_rounded,
        const Color(0xffa74225),
      ),
      TrialOutcome.damaged => (
        const Color(0xfff6d4ca),
        Icons.warning_amber_rounded,
        const Color(0xffa74225),
      ),
      null => (null, null, _DeliveryTrialsPageState._ink),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color:
              outcomeSurface ??
              (selected ? const Color(0xffffdea0) : const Color(0xfff7e8c7)),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? const Color(0xffd38b42) : const Color(0x00d38b42),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Semantics(
            selected: selected,
            button: canSelect,
            child: InkWell(
              key: ValueKey('trial-parcel-${parcel.id}'),
              borderRadius: BorderRadius.circular(9),
              onTap: canSelect ? onSelect : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 36),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: selected
                            ? const Color(0xffeab058)
                            : const Color(0xffe0cfa8),
                        child: Icon(
                          outcomeIcon ??
                              (selected
                                  ? Icons.check_rounded
                                  : Icons.inventory_2_outlined),
                          size: 15,
                          color: outcomeColor,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              trialPlaceName(context, parcel.place),
                              style: const TextStyle(
                                color: _DeliveryTrialsPageState._ink,
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              status,
                              style: TextStyle(
                                color: forecastWarning
                                    ? TrialsColors.coralDeep
                                    : outcomeColor,
                                fontWeight: outcome == null
                                    ? FontWeight.w500
                                    : FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (onEarlier case final move?)
                        IconButton(
                          key: ValueKey('trial-earlier-${parcel.id}'),
                          tooltip: context.localization.trialMoveEarlier,
                          icon: const Icon(
                            Icons.arrow_upward_rounded,
                            size: 18,
                          ),
                          onPressed: move,
                        )
                      else
                        AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 190),
                          transitionBuilder: (child, animation) =>
                              ScaleTransition(scale: animation, child: child),
                          child: selected && outcome == null
                              ? const Icon(
                                  Icons.inventory_2_rounded,
                                  size: 16,
                                  color: _DeliveryTrialsPageState._ink,
                                )
                              : const SizedBox(width: 16),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The speed-medal target in the order panel, dimmed once it can no longer be won.
class _MedalChip extends StatelessWidget {
  const _MedalChip({required this.par, required this.live});

  final int par;
  final bool live;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: context.localization.trialMedalGoal(par),
    child: AnimatedOpacity(
      opacity: live ? 1 : .45,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      child: DecoratedBox(
        key: const ValueKey('trial-medal-target'),
        decoration: BoxDecoration(
          color: live ? _DeliveryTrialsPageState._gold : TrialsColors.border,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.bolt_rounded,
                size: 14,
                color: _DeliveryTrialsPageState._ink,
              ),
              Text(
                context.localization.trialElapsedSeconds(par),
                style: const TextStyle(
                  color: _DeliveryTrialsPageState._ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _StarRow extends StatelessWidget {
  const _StarRow({required this.count, this.goals});

  final int count;
  final List<int>? goals;
  @override
  Widget build(BuildContext context) => Semantics(
    label: context.localization.trialStars(count),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < 3; index++) ...[
          Icon(
            index < count ? Icons.star_rounded : Icons.star_outline_rounded,
            color: index < count
                ? const Color(0xff9e5018)
                : const Color(0xff7b654a),
            size: 16,
          ),
          if (goals case final goals?)
            Text(
              '${goals[index]}',
              style: const TextStyle(
                color: _DeliveryTrialsPageState._ink,
                fontSize: 11,
              ),
            ),
        ],
      ],
    ),
  );
}

/// A tip that floats over the map until it is tapped or fades.
class _Tip {
  const _Tip({
    required this.id,
    required this.at,
    required this.coins,
    required this.until,
  });

  final int id;
  final Offset at;
  final int coins;
  final double until;
}
