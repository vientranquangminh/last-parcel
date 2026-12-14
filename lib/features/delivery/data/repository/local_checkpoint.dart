import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../model/achievement.dart';
import '../model/city_project.dart';
import '../model/daily_offers.dart';
import '../model/dispatch_rule.dart';
import '../model/delivery_plan.dart';
import '../model/garage.dart';
import '../model/road_graph.dart';
import '../model/prototype_day.dart';
import '../model/shift_challenge.dart';
import '../state/delivery_day_state.dart';

class UnsupportedCheckpoint implements Exception {}

class LocalCheckpoint {
  LocalCheckpoint(this.directory);
  static const latestSchema = 8;
  static const _pairSchema = 3;
  static const _stampSchema = 4;
  static const _projectSchema = 5;
  static const _ruleSchema = 6;
  static const _eventSchema = 7;
  static const _achievementSchema = 8;
  static const maxOffers = 10;
  final Directory directory;
  File get _primary => File('${directory.path}/guest.json');
  File get _backup => File('${directory.path}/guest.backup');
  bool recovered = false;

  DeliveryDayState load(RoadGraph base) {
    if (!_primary.existsSync() && !_backup.existsSync()) {
      return DeliveryDayState();
    }
    try {
      return decode(_primary.readAsStringSync(), base);
    } on UnsupportedCheckpoint {
      rethrow;
    } catch (_) {
      final state = decode(_backup.readAsStringSync(), base);
      recovered = true;
      return state;
    }
  }

  bool get hasSnapshot => _primary.existsSync() || _backup.existsSync();

  String? get payload => recovered
      ? _backup.readAsStringSync()
      : _primary.existsSync()
      ? _primary.readAsStringSync()
      : null;

  void save(DeliveryDayState state) => writePayload(encode(state));

  static String encode(DeliveryDayState state) {
    final garage = state.garage;
    final pair = state.daily?.pair;
    final rule = state.rule;
    final helper = state.helperPlan;
    return jsonEncode({
      'schemaVersion': latestSchema,
      'contentVersion': 1,
      'mapVersion': 1,
      'day': state.day,
      'onTime': state.onTime,
      'phase': state.phase.name,
      'rankedShift': state.rankedShift,
      'stamps': {
        for (final entry in state.stamps.entries)
          entry.key.toString(): entry.value.map((stamp) => stamp.name).toList(),
      },
      'openingCoins': state.openingCoins,
      'coins': state.coins,
      'doubledProfit': state.doubledProfit,
      'vipClaimed': state.vipClaimed,
      'tutorialSkipped': state.tutorialSkipped,
      'achievements': [
        for (final achievement in Achievement.values)
          if (state.achievements.contains(achievement)) achievement.name,
      ],
      'projects': [
        for (final project in CityProject.values)
          if (state.projects.contains(project)) project.name,
      ],
      'active': garage.active.name,
      'owned': garage.owned.map((v) => v.name).toList(),
      'levels': [
        for (final entry in garage.levels.entries)
          [entry.key.$1.name, entry.key.$2.name, entry.value],
      ],
      'offers': [
        for (final order in state.offers)
          [
            order.id,
            order.destinationNodeId,
            order.type.name,
            order.size,
            order.reward,
            order.deadlineMinutes,
            order.serviceMinutes,
          ],
      ],
      'selected': state.selected.map((o) => o.id).toList(),
      if (rule != null)
        'rule': [
          rule.vehicle.name,
          rule.orderType?.name,
          rule.cargoLimit,
          rule.returnBy,
          rule.paused,
        ],
      if (helper != null)
        'helper': helper.stops.map((stop) => stop.order.id).toList(),
      if (pair != null) 'pair': [pair.firstId, pair.secondId, pair.reward],
      if (state.daily?.event case final event?) 'event': event.name,
      'roads': {
        for (final edge in state.daily?.graph.edges ?? const <RoadEdge>[])
          if (edge.isClosed || edge.isRough || edge.trafficMultiplier != 1)
            edge.id: [edge.isClosed, edge.isRough, edge.trafficMultiplier],
      },
    });
  }

  void writePayload(String json) {
    directory.createSync(recursive: true);
    final temp = File('${_primary.path}.tmp')
      ..writeAsStringSync(json, flush: true);
    if (!recovered && _primary.existsSync()) {
      File('${_backup.path}.tmp')
        ..writeAsStringSync(_primary.readAsStringSync(), flush: true)
        ..renameSync(_backup.path);
    }
    temp.renameSync(_primary.path);
    recovered = false;
  }

  static DeliveryDayState decode(String raw, RoadGraph base) {
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final schema = data['schemaVersion'] as int;
    if (schema > latestSchema) throw UnsupportedCheckpoint();
    if (schema < 1) throw const FormatException();
    for (final key in ['contentVersion', 'mapVersion']) {
      final version = data[key] as int;
      if (version > 1) throw UnsupportedCheckpoint();
      if (version != 1) throw const FormatException();
    }
    final day = data['day'] as int;
    final onTime = data['onTime'] as int;
    final opening = data['openingCoins'] as int;
    final coins = data['coins'] as int;
    if (day < 1 || onTime < 0 || opening < 0 || coins < 0) {
      throw const FormatException();
    }
    final phase = DeliveryPhase.values.byName(data['phase']);
    var garage = const Garage.initial();
    final owned = (data['owned'] as List).cast<String>();
    if (!owned.contains('bicycle') || !owned.contains(data['active'])) {
      throw const FormatException();
    }
    for (final name in owned) {
      garage = garage.select(FleetVehicle.values.byName(name));
    }
    for (final row in data['levels'] as List) {
      final level = row[2] as int;
      if (!owned.contains(row[0]) || level < 1 || level > 3) {
        throw const FormatException();
      }
      garage = garage.select(FleetVehicle.values.byName(row[0]));
      final upgrade = Upgrade.values.byName(row[1]);
      if (garage.level(upgrade) != 0 || garage.price(upgrade) == null) {
        throw const FormatException();
      }
      for (var i = 0; i < level; i++) {
        garage = garage.upgrade(upgrade);
      }
    }
    garage = garage.select(FleetVehicle.values.byName(data['active']));
    final changes = data['roads'] as Map<String, dynamic>;
    final graph = RoadGraph(
      base.nodes.values,
      base.edges.map((edge) {
        final condition = changes.remove(edge.id);
        if (condition == null) return edge;
        return RoadEdge(
          id: edge.id,
          from: edge.from,
          to: edge.to,
          baseSpeedKph: edge.baseSpeedKph,
          distanceMeters: edge.distanceMeters,
          allowedVehicleTags: edge.allowedVehicleTags,
          isClosed: condition[0],
          isRough: condition[1],
          trafficMultiplier: (condition[2] as num).toDouble(),
        );
      }),
    );
    if (changes.isNotEmpty) throw const FormatException();
    final offers = [
      for (final row in data['offers'] as List)
        DeliveryOrder(
          id: row[0],
          destinationNodeId: row[1],
          type: OrderType.values.byName(row[2]),
          size: row[3],
          reward: row[4],
          deadlineMinutes: row[5],
          serviceMinutes: row[6],
        ),
    ];
    if (offers.isEmpty ||
        offers.length > maxOffers ||
        offers.map((o) => o.id).toSet().length != offers.length ||
        offers.any(
          (o) =>
              graph.nodes[o.destinationNodeId]?.kind != RoadNodeKind.delivery ||
              o.size < 1 ||
              o.reward < 0 ||
              o.deadlineMinutes < 0 ||
              o.serviceMinutes < 0,
        )) {
      throw const FormatException();
    }
    final selected = [
      for (final id in data['selected'] as List)
        offers.singleWhere((order) => order.id == id),
    ];
    if (selected.toSet().length != selected.length) {
      throw const FormatException();
    }
    DeliveryPair? pair;
    if (schema == _pairSchema ||
        (schema > _pairSchema && data.containsKey('pair'))) {
      final offerIds = offers.map((order) => order.id).toSet();
      final rawPair = data['pair'];
      if (rawPair
          case [final String first, final String second, final int reward]
          when first != second &&
              offerIds.containsAll([first, second]) &&
              reward > 0) {
        pair = (firstId: first, secondId: second, reward: reward);
      } else {
        throw const FormatException('Invalid delivery pair.');
      }
    }
    final projectNames = schema >= _projectSchema
        ? (data['projects'] as List).cast<String>()
        : const <String>[];
    final projects = projectNames.map(CityProject.values.byName).toSet();
    if (projects.length != projectNames.length) {
      throw const FormatException('Invalid city projects.');
    }
    final roads = withCityProjects(graph, projects);
    final achievementNames = schema >= _achievementSchema
        ? (data['achievements'] as List).cast<String>()
        : const <String>[];
    final achievements = achievementNames
        .map(Achievement.values.byName)
        .toSet();
    if (achievements.length != achievementNames.length) {
      throw const FormatException('Invalid achievements.');
    }
    DispatchRule? rule;
    if (schema >= _ruleSchema && data['rule'] != null) {
      final row = data['rule'] as List;
      if (row case [
        final String vehicle,
        final String? type,
        final int cargoLimit,
        final int returnBy,
        final bool paused,
      ]) {
        rule = DispatchRule(
          vehicle: FleetVehicle.values.byName(vehicle),
          orderType: type == null ? null : OrderType.values.byName(type),
          cargoLimit: cargoLimit,
          returnBy: returnBy,
          paused: paused,
        );
      }
      if (rule == null ||
          !rule.isValid ||
          !garage.owned.contains(rule.vehicle)) {
        throw const FormatException('Invalid dispatch rule.');
      }
    }
    DeliveryPlan? helperPlan;
    if (schema >= _ruleSchema && data['helper'] != null) {
      final ids = (data['helper'] as List).cast<String>();
      final orders = [
        for (final id in ids) offers.singleWhere((order) => order.id == id),
      ];
      if (phase == DeliveryPhase.planning ||
          rule == null ||
          rule.vehicle == garage.active ||
          orders.isEmpty ||
          orders.length > DispatchRule.maxStops ||
          orders.toSet().length != orders.length ||
          orders.any(selected.contains)) {
        throw const FormatException('Invalid auto-dispatched route.');
      }
      helperPlan = planDelivery(
        graph: roads,
        vehicle: garage.select(rule.vehicle).vehicle,
        orders: orders,
        shiftMinutes: prototypeShiftMinutes,
      );
      if (!helperPlan.canDispatch) throw const FormatException();
    }
    final plan = phase == DeliveryPhase.planning
        ? null
        : planDelivery(
            graph: roads,
            vehicle: garage.vehicle,
            orders: selected,
            shiftMinutes: prototypeShiftMinutes,
            pair: pair,
          );
    if (plan != null && !plan.canDispatch) throw const FormatException();
    final expected = phase == DeliveryPhase.summary
        ? max(0, opening + plan!.profit + (helperPlan?.profit ?? 0))
        : opening;
    if (expected != coins) throw const FormatException();
    final stamps = <int, Set<ShiftStamp>>{};
    final rankedShift = schema >= _stampSchema && data['rankedShift'] as bool;
    if (schema >= _stampSchema) {
      final rawStamps = data['stamps'] as Map<String, dynamic>;
      for (final entry in rawStamps.entries) {
        final shift = int.tryParse(entry.key);
        if (shift == null ||
            shift.toString() != entry.key ||
            shift < 1 ||
            shift > day ||
            (shift > 30 && shift != day)) {
          throw const FormatException('Invalid stamped shift.');
        }
        final names = (entry.value as List).cast<String>();
        final record = names.map(ShiftStamp.values.byName).toSet();
        if (record.length != names.length || record.isEmpty) {
          throw const FormatException('Invalid shift stamps.');
        }
        stamps[shift] = record;
      }
    }
    return DeliveryDayState(
      day: day,
      rankedShift: rankedShift,
      stamps: stamps,
      projects: projects,
      rule: rule,
      helperPlan: helperPlan,
      achievements: achievements,
      onTime: onTime,
      garage: garage,
      openingCoins: opening,
      coins: coins,
      selected: selected,
      doubledProfit: data['doubledProfit'] as bool? ?? false,
      vipClaimed: data['vipClaimed'] as bool? ?? false,
      tutorialSkipped: data['tutorialSkipped'] as bool? ?? false,
      phase: phase,
      dispatchedPlan: plan,
      daily: DailyOffers(
        graph,
        offers,
        pair: pair,
        day: day,
        event: schema >= _eventSchema && data['event'] != null
            ? DayEvent.values.byName(data['event'] as String)
            : null,
      ),
    );
  }
}
