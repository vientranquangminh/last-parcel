import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_theme.dart';
import '../../../../common/utils/game_diagnostics.dart';
import '../../../../navigation/route_const.dart';
import '../../data/model/delivery_reward.dart';
import '../../data/model/delivery_trial.dart';
import '../../data/model/trial_campaign.dart';
import '../../data/repository/rewarded_video.dart';
import '../widget/trial_map.dart';
import '../widget/trials_dialog.dart';
import '../widget/trials_result_dialog.dart';
import '../widget/trials_settings_dialog.dart';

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
  Map<int, int> _failures = {};
  Set<int> _hints = {};
  RewardedVideo? _video;
  Timer? _hintVideoGrace;
  int _chapter = 0;
  TrialRun? _run;
  bool _loadError = false;
  bool _planningMap = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_tick);
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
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
    _hintVideoGrace?.cancel();
    _video?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final records = {
        for (var number = 1; number <= TrialCampaign.levelCount; number++)
          number: (prefs.getInt('$_keyPrefix$number') ?? 0).clamp(0, 3),
      };
      setState(() {
        _preferences = prefs;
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
        _chapter = TrialCampaign.chapter(_nextLevel);
        if (records.values.every((stars) => stars == 0)) {
          _run = TrialRun(TrialCampaign.level(1));
        }
      });
    } on Object {
      if (mounted) setState(() => _loadError = true);
    }
  }

  void _tick(Duration elapsed) {
    if (elapsed - _last < _frame) return;
    final delta = elapsed - _last;
    _last = elapsed;
    final run = _run!;
    setState(() => run.advance(delta.inMicroseconds / 1e6));
    if (!run.finished) return;
    _ticker.stop();
    unawaited(_save(run));
    if (run.stars > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            identical(run, _run) &&
            ModalRoute.isCurrentOf(context) != false) {
          unawaited(_showResult(run));
        }
      });
    }
  }

  bool _hasNext(TrialRun run) =>
      run.stars > 0 && run.level.number < TrialCampaign.levelCount;

  void _openNext(TrialRun run) =>
      _open(_hasNext(run) ? TrialCampaign.level(run.level.number + 1) : null);

  Future<void> _showResult(TrialRun run) async {
    final action = await showTrialsDialog<TrialResultAction>(
      context,
      (_) => TrialsResultDialog(
        level: run.level.number,
        stars: run.stars,
        seconds: run.now.ceil(),
        onTime: run.onTime,
        parcels: run.level.parcels.length,
        hasNext: _hasNext(run),
        parSeconds: TrialCampaign.parSeconds(run.level.number),
        newBest: identical(_recordRun, run),
      ),
    );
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
    setState(() {
      _records[level] = math.max(stars, previousBest);
      _failures[level] = failures;
      if (record) {
        _bestTimes[level] = time;
        _recordRun = run;
      }
    });
    GameDiagnostics.event('trial_finished', {
      'level': level,
      'stars': stars,
      'consecutive_failures': failures,
      'hint_revealed': _hints.contains(level).toString(),
    });
    if (level > TrialCampaign.authoredCount &&
        failures >= _hintAfter &&
        !_hints.contains(level)) {
      _prepareHintVideo();
    }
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
    final par = TrialCampaign.parSeconds(number);
    return best != null && par != null && best <= par;
  }

  int get _nextLevel {
    final lastCleared = _records.entries.fold<int>(
      0,
      (last, record) => record.value > 0 ? math.max(last, record.key) : last,
    );
    return math.min(TrialCampaign.levelCount, lastCleared + 1);
  }

  void _prepareHintVideo() {
    if (_video != null || !RewardedVideo.trialHintEnabled) return;
    final video = RewardedVideo(placements: const {DeliveryReward.trialHint});
    _video = video;
    _hintVideoGrace = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _hintVideoGrace = null);
    });
    video.addListener(() {
      if (mounted) setState(() {});
    });
    unawaited(video.start());
  }

  Future<void> _revealHint(int number, {required bool rewarded}) async {
    if (!mounted || _hints.contains(number)) return;
    setState(() => _hints.add(number));
    GameDiagnostics.event('trial_hint_revealed', {
      'level': number,
      'rewarded': rewarded.toString(),
    });
    try {
      if (await _preferences!.setBool('$_hintPrefix$number', true)) return;
    } on Object {
      // Preserve access to the hint while the current session remains open.
    }
    _saveError();
  }

  void _dispatch() {
    final run = _run!;
    setState(run.dispatch);
    if (run.started && !_ticker.isActive) _startClock();
  }

  void _togglePause() {
    final run = _run!;
    setState(() => run.paused = !run.paused);
    if (run.paused) {
      _ticker.stop();
    } else {
      _startClock();
    }
  }

  void _startClock() {
    _last = Duration.zero;
    _ticker.start();
  }

  void _open(DeliveryTrial? level) {
    if (_video?.isShowing == true) return;
    _ticker.stop();
    if (_run?.finished == true && _run?.level.number == level?.number) {
      GameDiagnostics.event('trial_retried', {'level': level!.number});
    }
    setState(() {
      _run = level == null ? null : TrialRun(level);
      if (level != null) _chapter = TrialCampaign.chapter(level.number);
      _planningMap = false;
    });
  }

  Future<void> _showSettings(BuildContext context) async {
    final run = _run;
    final pause = run != null && run.started && !run.finished && !run.paused;
    if (pause) _togglePause();
    final openWarehouse = await showTrialsDialog<bool>(
      context,
      (_) => TrialsSettingsDialog(canOpenWarehouse: run == null, video: _video),
    );
    if (!mounted || !context.mounted) return;
    if (openWarehouse == true) {
      context.go(AppRoutePath.delivery);
    } else if (pause &&
        identical(run, _run) &&
        (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) ==
            AppLifecycleState.resumed) {
      _togglePause();
    }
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
    onPressed: () => _showSettings(context),
    icon: const Icon(Icons.settings_rounded, size: 21),
  );

  String _title(BuildContext context, int level) {
    final strings = context.localization;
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
    if (run.waitingFor case final stop?) {
      return strings.trialWaitingFor(stop.opensAt);
    }
    if (run.started) {
      if (run.queuedPickup != null) return strings.trialExpressQueued;
      if (!run.atDepot) return strings.trialDriving;
      return strings.trialReload;
    }
    if (run.level.number > TrialCampaign.authoredCount) {
      return _strategy(context, run.level.number);
    }
    return switch (run.level.number) {
      1 => run.cargo.isEmpty ? strings.trialFirstPick : strings.trialFirstGo,
      2 => strings.trialPairHint,
      3 => strings.trialBridgeHint,
      4 => strings.trialRoughHint,
      5 => strings.trialHarborHint,
      7 => strings.trialDockWindowHint,
      8 => strings.trialExpressHint,
      9 => strings.trialCargoPairHint,
      _ => strings.trialRushHourHint,
    };
  }

  String _strategy(BuildContext context, int number) {
    final strings = context.localization;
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
  Widget build(BuildContext context) => Theme(
    data: AppTheme.deliveryTheme(Theme.of(context)),
    child: Builder(
      builder: (context) {
        final strings = context.localization;
        final run = _run;
        return Scaffold(
          backgroundColor: _ink,
          body: SafeArea(
            minimum: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
        );
      },
    ),
  );

  Widget _levels(BuildContext context) {
    final strings = context.localization;
    final cleared = _records.values.where((stars) => stars > 0).length;
    final first = TrialCampaign.firstLevel(_chapter);
    final last = TrialCampaign.lastLevel(_chapter);
    final compact = MediaQuery.sizeOf(context).width < 440;
    final playNext = cleared < TrialCampaign.levelCount
        ? _action(
            strings.trialContinue(_nextLevel),
            key: const ValueKey('trial-continue'),
            onPressed: () => _open(TrialCampaign.level(_nextLevel)),
          )
        : null;
    final chapters = [
      strings.trialChapterTraining,
      strings.trialChapterCity,
      strings.trialChapterTimed,
      strings.trialChapterExpert,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cleared == TrialCampaign.levelCount
                        ? strings.trialLevelsDone
                        : strings.trialTitle,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(color: _light, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    strings.trialProgress(cleared, TrialCampaign.levelCount),
                    style: const TextStyle(color: _light, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (!compact && playNext != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 162),
                child: playNext,
              ),
            const SizedBox(width: 8),
            _hudControls([_settingsButton(context)]),
          ],
        ),
        if (compact && playNext != null) playNext,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (index, label) in chapters.indexed)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    key: ValueKey('trial-chapter-$index'),
                    label: Text(label),
                    selected: _chapter == index,
                    onSelected: (_) => setState(() => _chapter = index),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            key: PageStorageKey('trial-chapter-grid-$_chapter'),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 245,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: 80,
            ),
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: last - first + 1,
            itemBuilder: (context, index) {
              final number = first + index;
              final unlocked =
                  number <= _nextLevel || (_records[number] ?? 0) > 0;
              return FilledButton(
                key: ValueKey('trial-level-$number'),
                onPressed: unlocked
                    ? () => _open(TrialCampaign.level(number))
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: _light,
                  foregroundColor: _ink,
                  disabledBackgroundColor: const Color(0xff42595e),
                  disabledForegroundColor: Colors.white70,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(strings.trialLevel(number)),
                    Text(
                      _title(context, number),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    if (unlocked)
                      _StarRow(
                        count: _records[number] ?? 0,
                        medal: _hasMedal(number),
                      )
                    else
                      Tooltip(
                        message: strings.trialLocked,
                        child: const Icon(Icons.lock_outline, size: 16),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _play(BuildContext context, TrialRun run) {
    final strings = context.localization;
    final gate = run.level.gate;
    final gateIsBridge = run.level.gateIsBridge;
    final time = math.max(0, run.level.seconds - run.now.floor());
    final map = ClipRRect(
      key: const ValueKey('trial-map'),
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          TrialMap(
            run: run,
            planning: _planningMap,
            onSelect: (parcel) => setState(() => run.choose(parcel)),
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
                      run.now < gate.closesAt
                          ? (gateIsBridge
                                ? strings.trialBridgeCloses
                                : strings.trialGateCloses)(
                              (gate.closesAt - run.now).ceil(),
                            )
                          : gate.blocks(run.now)
                          ? (gateIsBridge
                                ? strings.trialBridgeOpens
                                : strings.trialGateOpens)(
                              (gate.opensAt - run.now).ceil(),
                            )
                          : gateIsBridge
                          ? strings.trialBridgeOpen
                          : strings.trialGateOpen,
                      style: const TextStyle(
                        color: _light,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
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
          if (run.paused)
            ColoredBox(
              color: _ink.withValues(alpha: .72),
              child: Center(
                child: FilledButton.icon(
                  onPressed: _togglePause,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(strings.trialResume),
                ),
              ),
            ),
        ],
      ),
    );
    final panel = _panel(context, run);
    final compact = MediaQuery.sizeOf(context).width < 440;
    final planTooltip = _planningMap
        ? strings.trialClosePlan
        : strings.trialOpenPlan;
    final clock = Text(
      run.started ? strings.trialTime(time) : strings.trialClock(time),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: _light,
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
              onPressed: () => _open(null),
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
                constraints: const BoxConstraints(maxWidth: 150),
                child: clock,
              ),
            const SizedBox(width: 8),
            _hudControls([
              IconButton(
                key: const ValueKey('trial-map-mode'),
                style: _hudButtonStyle,
                onPressed: () => setState(() => _planningMap = !_planningMap),
                tooltip: planTooltip,
                icon: Text(
                  _planningMap ? '3D' : '2D',
                  style: const TextStyle(
                    color: _light,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (run.started && !run.finished)
                IconButton(
                  tooltip: run.paused
                      ? strings.trialResume
                      : strings.trialPause,
                  style: _hudButtonStyle,
                  onPressed: _togglePause,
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
    final estimates = run.receivingEstimates;
    final result = run.finished;
    final pending = level.parcels.where(
      (parcel) => run.arrivalOf(parcel) == null,
    );
    final delivered =
        level.parcels.where((parcel) => run.arrivalOf(parcel) != null).toList()
          ..sort(
            (a, b) => run.arrivalOf(b)!.time.compareTo(run.arrivalOf(a)!.time),
          );
    Widget row(TrialParcel parcel) => _ParcelRow(
      parcel: parcel,
      badge: String.fromCharCode(65 + level.parcels.indexOf(parcel)),
      status: _parcelStatus(context, run, parcel, estimates[parcel]),
      outcome: run.arrivalOf(parcel)?.outcomeFor(parcel),
      selected: cargo.contains(parcel),
      canSelect: run.canChoose(parcel),
      onSelect: () => setState(() => run.choose(parcel)),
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
                    strings.trialOnTime(run.onTime, level.parcels.length),
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (TrialCampaign.parSeconds(level.number) case final par?)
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
                  if (!result) ...[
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
                    _hintCard(context, level.number),
                  if (pending.isNotEmpty) ...[
                    _OrderSection(
                      title: result
                          ? strings.trialUndelivered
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
                      onPressed: _video?.isShowing == true
                          ? null
                          : () => _open(level),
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
            else if (run.atDepot)
              _action(
                '${strings.trialDispatch} · ${strings.trialCargo(cargo.length)}',
                key: const ValueKey('trial-dispatch'),
                onPressed: cargo.isEmpty || run.paused ? null : _dispatch,
              )
            else
              _action(
                run.target == trialDepot
                    ? strings.trialReturning
                    : strings.trialReturn,
                key: const ValueKey('trial-return'),
                onPressed: run.paused || run.target == trialDepot
                    ? null
                    : () => setState(run.returnToDepot),
              ),
          ],
        ),
      ),
    );
  }

  Widget _hintCard(BuildContext context, int number) {
    final strings = context.localization;
    final known = _hints.contains(number);
    final video = _video;
    final canWatch =
        number > TrialCampaign.authoredCount &&
        video?.canShow(DeliveryReward.trialHint) == true;
    final checkingVideo =
        number > TrialCampaign.authoredCount &&
        !canWatch &&
        _hintVideoGrace?.isActive == true;
    final firstTrip = known
        ? TrialCampaign.firstTrip(number)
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
              icon: Icon(
                canWatch ? Icons.play_circle_outline : Icons.lightbulb_outline,
              ),
              label: Text(
                canWatch
                    ? strings.trialWatchHint
                    : checkingVideo
                    ? strings.trialCheckingHint
                    : strings.trialRevealHint,
              ),
              onPressed: video?.isShowing == true || checkingVideo
                  ? null
                  : () {
                      if (canWatch && video != null) {
                        unawaited(
                          video.show(DeliveryReward.trialHint, () {
                            unawaited(_revealHint(number, rewarded: true));
                          }),
                        );
                      } else {
                        unawaited(_revealHint(number, rewarded: false));
                      }
                    },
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
    int? estimate,
  ) {
    final strings = context.localization;
    final arrival = run.arrivalOf(parcel);
    if (arrival != null) {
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
    return [
      if (parcel.opensAt > 0)
        strings.trialReceivingWindow(parcel.opensAt, parcel.deadline)
      else
        strings.trialDue(parcel.deadline),
      if (parcel.fragile) strings.trialFragile,
      if (estimate != null) strings.trialEta(estimate),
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
  }) => FilledButton(
    key: key,
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: _gold,
      foregroundColor: _ink,
    ),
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
                            onPressed: () => onSelect(route),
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
    required this.badge,
    required this.status,
    required this.outcome,
    required this.selected,
    required this.canSelect,
    required this.onSelect,
  });

  final TrialParcel parcel;
  final String badge;
  final String status;
  final TrialOutcome? outcome;
  final bool selected;
  final bool canSelect;
  final VoidCallback onSelect;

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
                        child: outcomeIcon == null
                            ? Text(
                                badge,
                                style: const TextStyle(
                                  color: _DeliveryTrialsPageState._ink,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                ),
                              )
                            : Icon(outcomeIcon, size: 15, color: outcomeColor),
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
                                color: outcomeColor,
                                fontWeight: outcome == null
                                    ? FontWeight.w500
                                    : FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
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
  const _StarRow({required this.count, this.goals, this.medal = false});

  final int count;
  final List<int>? goals;
  final bool medal;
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
        if (medal)
          Tooltip(
            message: context.localization.trialMedal,
            child: const Icon(
              Icons.bolt_rounded,
              key: ValueKey('trial-medal'),
              color: Color(0xff9e5018),
              size: 16,
            ),
          ),
      ],
    ),
  );
}
