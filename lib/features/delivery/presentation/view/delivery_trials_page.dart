import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_theme.dart';
import '../../../../common/widgets/orientation_policy.dart';
import '../../../../navigation/route_const.dart';
import '../../data/model/delivery_trial.dart';
import '../widget/trial_map.dart';

class DeliveryTrialsPage extends StatefulWidget {
  const DeliveryTrialsPage({super.key});

  @override
  State<DeliveryTrialsPage> createState() => _DeliveryTrialsPageState();
}

class _DeliveryTrialsPageState extends State<DeliveryTrialsPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _keyPrefix = 'trial_stars_';
  static const _frame = Duration(milliseconds: 32);
  static const _ink = Color(0xff1e383f);
  static const _light = Color(0xfffff4d7);
  static const _gold = Color(0xfff4bd61);

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  VoidCallback? _restoreOrientation;
  SharedPreferences? _preferences;
  Map<int, int> _records = {};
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
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restoreOrientation ??= OrientationPolicy.preferLandscape(context);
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
    _restoreOrientation?.call();
    _ticker.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final records = {
        for (final level in DeliveryTrial.levels)
          level.number: (prefs.getInt('$_keyPrefix${level.number}') ?? 0).clamp(
            0,
            3,
          ),
      };
      setState(() {
        _preferences = prefs;
        _records = records;
        if (records.values.every((stars) => stars == 0)) {
          _run = TrialRun(DeliveryTrial.levels.first);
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
  }

  Future<void> _save(TrialRun run) async {
    final level = run.level.number;
    final stars = run.stars;
    if (stars <= (_records[level] ?? 0)) return;
    setState(() => _records[level] = stars);
    try {
      final result = await _preferences!.setInt('$_keyPrefix$level', stars);
      if (result) return;
    } on Object {
      // The in-session record stays visible even if the device write fails.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.localization.trialSaveError)),
      );
    }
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
    _ticker.stop();
    setState(() {
      _run = level == null ? null : TrialRun(level);
      _planningMap = false;
    });
  }

  void _exit() => context.go(AppRoutePath.delivery);

  String _title(BuildContext context, DeliveryTrial level) {
    final strings = context.localization;
    return switch (level.number) {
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
                                onPressed: _exit,
                                child: Text(strings.trialCampaign),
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
    final complete = _records.values.every((stars) => stars > 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: _exit,
              icon: const Icon(Icons.warehouse_outlined, color: _light),
              tooltip: strings.trialCampaign,
            ),
            Expanded(
              child: Text(
                complete ? strings.trialLevelsDone : strings.trialTitle,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: _light, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        Expanded(
          child: GridView.extent(
            maxCrossAxisExtent: 280,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.8,
            padding: const EdgeInsets.all(12),
            children: [
              for (final level in DeliveryTrial.levels)
                Builder(
                  builder: (context) {
                    final unlocked =
                        level.number == 1 ||
                        level.isPlaytest ||
                        (_records[level.number - 1] ?? 0) > 0;
                    return FilledButton(
                      key: ValueKey('trial-level-${level.number}'),
                      onPressed: unlocked ? () => _open(level) : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: _light,
                        foregroundColor: _ink,
                        disabledBackgroundColor: const Color(0xff42595e),
                        disabledForegroundColor: Colors.white70,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(strings.trialLevel(level.number)),
                          Text(
                            _title(context, level),
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          if (unlocked)
                            _StarRow(count: _records[level.number] ?? 0)
                          else
                            Tooltip(
                              message: strings.trialLocked,
                              child: const Icon(Icons.lock_outline, size: 18),
                            ),
                        ],
                      ),
                    );
                  },
                ),
            ],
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: strings.trialLevels,
              onPressed: () => _open(null),
              icon: const Icon(Icons.grid_view_rounded, color: _light),
            ),
            Expanded(
              child: Text(
                '${strings.trialLevel(run.level.number)} · ${_title(context, run.level)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: _light, fontWeight: FontWeight.w900),
              ),
            ),
            Text(
              run.started ? strings.trialTime(time) : strings.trialClock(time),
              style: const TextStyle(
                color: _light,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: _planningMap
                  ? strings.trialClosePlan
                  : strings.trialOpenPlan,
              child: OutlinedButton.icon(
                key: const ValueKey('trial-map-mode'),
                onPressed: () => setState(() => _planningMap = !_planningMap),
                icon: Icon(
                  _planningMap ? Icons.view_in_ar_rounded : Icons.map_outlined,
                  size: 16,
                ),
                label: Text(_planningMap ? '3D' : '2D'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _light,
                  side: const BorderSide(color: Color(0xff638078)),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(50, 34),
                ),
              ),
            ),
            if (run.started && !run.finished)
              IconButton(
                tooltip: run.paused ? strings.trialResume : strings.trialPause,
                onPressed: _togglePause,
                icon: Icon(
                  run.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  color: _light,
                ),
              )
            else
              const SizedBox(width: 8),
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
    final hasNext = run.stars > 0 && level.number < DeliveryTrial.levels.length;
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
            if (result)
              Text(
                run.stars > 0 ? strings.trialClear : strings.trialMissed,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w900, color: _ink),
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
                if (result)
                  _StarRow(count: run.stars)
                else
                  _StarRow(
                    count: run.stars,
                    goals: level.number == 1 || level.isPlaytest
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
                  if (pending.isNotEmpty) ...[
                    _OrderSection(
                      title: result
                          ? strings.trialUndelivered
                          : level.isPlaytest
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
                      onPressed: () => _open(level),
                      child: Text(strings.trialReplay),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: _action(
                      hasNext ? strings.trialNext : strings.trialLevels,
                      key: const ValueKey('trial-next'),
                      onPressed: () => _open(
                        hasNext ? DeliveryTrial.levels[level.number] : null,
                      ),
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
      child: Material(
        color:
            outcomeSurface ??
            (selected ? const Color(0xffffdea0) : const Color(0xfff7e8c7)),
        borderRadius: BorderRadius.circular(9),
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
                    if (selected && outcome == null)
                      const Icon(
                        Icons.inventory_2_rounded,
                        size: 16,
                        color: _DeliveryTrialsPageState._ink,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
