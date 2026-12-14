import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../data/model/city_project.dart';
import '../../data/model/daily_offers.dart';
import '../../data/model/delivery_plan.dart';
import '../../data/model/garage.dart';
import '../../data/model/road_graph.dart';
import '../../data/repository/cosmetic_store.dart';
import 'delivery_map.dart';
import 'map_camera_controls.dart';

class CampaignMap extends StatefulWidget {
  const CampaignMap({
    super.key,
    required this.map,
    required this.district,
    this.helper,
    this.helperVehicle,
    this.day,
    this.featuredDistrict,
  });

  final DeliveryMap map;
  final District district;
  final DeliveryPlan? helper;
  final FleetVehicle? helperVehicle;
  final int? day;
  final District? featuredDistrict;

  @override
  State<CampaignMap> createState() => _CampaignMapState();
}

class _CampaignMapState extends State<CampaignMap> {
  static const _channelName = 'last_parcel/godot_map';
  static bool get _canEmbed => !kIsWeb && Platform.isAndroid;

  MethodChannel? _channel;
  Timer? _startup;
  bool _ready = false;
  bool _failed = false;
  String _scene = '';
  final _frameClock = Stopwatch()..start();
  int _lastFrame = -100;
  double? _lastProgress;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_canEmbed) _updateScene();
  }

  @override
  void didUpdateWidget(CampaignMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_canEmbed || _failed) return;
    final before = oldWidget.map;
    final map = widget.map;
    if (oldWidget.district != widget.district ||
        oldWidget.day != widget.day ||
        oldWidget.featuredDistrict != widget.featuredDistrict ||
        oldWidget.helper != widget.helper ||
        oldWidget.helperVehicle != widget.helperVehicle ||
        before.graph != map.graph ||
        before.event != map.event ||
        before.plan != map.plan ||
        before.vehicle != map.vehicle ||
        !listEquals(before.orders, map.orders) ||
        !listEquals(before.available, map.available) ||
        !listEquals(before.reactions, map.reactions) ||
        before.parkedNodeId != map.parkedNodeId ||
        !setEquals(before.cosmetics, map.cosmetics) ||
        (before.onToggle == null) != (map.onToggle == null)) {
      _updateScene();
    }
    if (before.journeyProgress != map.journeyProgress) {
      _sendProgress(force: map.journeyProgress == null);
    }
  }

  void _updateScene() {
    final map = widget.map;
    final graph = map.graph;
    final streets = <(String, String), List<RoadEdge>>{};
    for (final edge in graph.edges) {
      final pair = edge.from.compareTo(edge.to) < 0
          ? (edge.from, edge.to)
          : (edge.to, edge.from);
      streets.putIfAbsent(pair, () => []).add(edge);
    }
    final strings = context.localization;
    final helper = widget.helper;
    final helperVehicle = widget.helperVehicle;
    final helperOrders = [
      for (final stop in helper?.stops ?? const <DeliveryStop>[]) stop.order,
    ];
    final scene = jsonEncode({
      'district': widget.district.index,
      'day': ?widget.day,
      'focus': ?widget.featuredDistrict?.index,
      'event': map.event?.name ?? '',
      'depot': graph.depot.id,
      'depotLabel': strings.deliveryDepot,
      'nodes': {
        for (final node in graph.nodes.values)
          node.id: {
            'x': node.x,
            'y': node.y,
            'district': District.values.byName(node.districtId).index,
            if (deliveryLandmark(node.id) case final landmark?) ...{
              'landmark': landmark.name,
              'name': deliveryStopName(context, node.id),
            },
          },
      },
      'roads': [
        for (final MapEntry(key: (from, to), value: roads) in streets.entries)
          {
            'from': from,
            'to': to,
            'label': roads.every((edge) => edge.isClosed)
                ? strings.roadwork
                : roads.any((edge) => edge.isRough)
                ? strings.roughRoad
                : roads.any((edge) => DayEvent.isJammed(edge, map.event))
                ? strings.congestion
                : '',
            'surface': roads.any((edge) => edge.isRough)
                ? 'rough'
                : roads.any(
                    (edge) =>
                        DayEvent.isJammed(edge, map.event) ||
                        (map.event == DayEvent.rushHour &&
                            edge.baseSpeedKph >= DayEvent.mainRoadKph),
                  )
                ? 'traffic'
                : '',
            'closed': roads.every((edge) => edge.isClosed),
            'project': roads.any(
              (edge) => CityProject.forEdge(edge.id) != null,
            ),
          },
      ],
      'parked': map.parkedNodeId ?? graph.depot.id,
      'layout': ?graph.layout?.json,
      'orders': [
        if (map.reactions case final reactions?)
          for (final reaction in reactions)
            if (!map.available.any((order) => order.id == reaction.id))
              {
                'id': reaction.id,
                'at': reaction.nodeId,
                'label': '',
                'number': 0,
                'late': false,
                'done': true,
                'arrive': reaction.at,
                'mood': reaction.mood.name,
                'earned': reaction.earned,
              },
        for (final order in map.available)
          {
            if (_stopOf(order) case (final stop, final auto)) ...{
              'arrive': stop.completionMinutes,
              'mood': stop.mood.name,
              'earned': stop.earned,
              'helper': auto,
            },
            'id': order.id,
            'at': order.destinationNodeId,
            'label': deliveryDestination(context, order),
            'number': map.orders.indexOf(order) + 1,
            'auto': helperOrders.indexOf(order) + 1,
            'late': map.plan.stops.any(
              (stop) => stop.order == order && !stop.isOnTime,
            ),
          },
      ],
      'interactive': map.onToggle != null,
      'van': map.vehicle.name,
      'scooterSkin': map.cosmetics.contains(Cosmetic.scooter),
      'depotSkin': map.cosmetics.contains(Cosmetic.depot),
      'minutes': map.plan.returnMinutes,
      if (helper != null && helperVehicle != null)
        'helper': {
          'van': helperVehicle.name,
          'minutes': helper.returnMinutes,
          'segments': [
            for (final segment in helper.segments)
              {
                'from': segment.edge.from,
                'to': segment.edge.to,
                'start': segment.start,
                'end': segment.end,
              },
          ],
        },
      'segments': [
        for (final segment in map.plan.segments)
          {
            'from': segment.edge.from,
            'to': segment.edge.to,
            'start': segment.start,
            'end': segment.end,
          },
      ],
    });
    if (_scene == scene) return;
    _scene = scene;
    if (_ready) unawaited(_send('scene', _scene));
  }

  /// Returns the planned stop for [order] and whether the auto courier makes it.
  (DeliveryStop, bool)? _stopOf(DeliveryOrder order) {
    for (final stop in widget.map.plan.stops) {
      if (stop.order == order) return (stop, false);
    }
    for (final stop in widget.helper?.stops ?? const <DeliveryStop>[]) {
      if (stop.order == order) return (stop, true);
    }
    return null;
  }

  Future<void> _send(String method, Object? value) async {
    try {
      await _channel?.invokeMethod<void>(method, value);
    } on PlatformException {
      _fallback();
    } on MissingPluginException {
      _fallback();
    }
  }

  void _sendProgress({bool force = false}) {
    final value = widget.map.journeyProgress;
    if (!_ready || _failed) return;
    final elapsed = _frameClock.elapsedMilliseconds;
    if (!force && (value == _lastProgress || elapsed - _lastFrame < 30)) return;
    _lastFrame = elapsed;
    _lastProgress = value;
    unawaited(_send('progress', value));
  }

  void _viewCreated(int id) {
    if (!mounted) return;
    _channel = MethodChannel('$_channelName/$id');
    _channel!.setMethodCallHandler((call) async {
      if (!mounted || _failed) return;
      switch (call.method) {
        case 'ready':
          _showScene();
        case 'failed':
          _fallback();
        case 'toggle':
          final map = widget.map;
          for (final order in map.available) {
            if (order.id == call.arguments) {
              map.onToggle?.call(order);
              break;
            }
          }
      }
    });
    _startup = Timer(const Duration(seconds: 18), _fallback);
    unawaited(_send('attach', null));
  }

  void _showScene() {
    if (_ready) return;
    _startup?.cancel();
    setState(() => _ready = true);
    unawaited(_send('scene', _scene));
    _sendProgress(force: true);
  }

  void _fallback() {
    if (!mounted || _failed) return;
    _startup?.cancel();
    setState(() => _failed = true);
  }

  @override
  void dispose() {
    _startup?.cancel();
    _channel?.setMethodCallHandler(null);
    _flatView.dispose();
    super.dispose();
  }

  final _flatView = TransformationController();

  /// Shows the drawn map with pinch zoom, drag and the camera buttons.
  Widget _buildFlatMap() => Stack(
    fit: StackFit.expand,
    children: [
      InteractiveViewer(
        transformationController: _flatView,
        maxScale: _flatMaxScale,
        child: widget.map,
      ),
      PositionedDirectional(
        end: 8.w,
        top: 8.h,
        child: MapCameraControls(onCommand: _moveFlatMap, canRotate: false),
      ),
    ],
  );

  static const _flatMaxScale = 4.0;
  static const _flatStep = 1.4;

  /// Zooms the drawn map around its centre, or resets it.
  void _moveFlatMap(MapCameraCommand command) {
    final size = context.size;
    if (size == null) return;
    final current = _flatView.value.getMaxScaleOnAxis();
    final target = switch (command) {
      MapCameraCommand.zoomIn => current * _flatStep,
      MapCameraCommand.zoomOut => current / _flatStep,
      MapCameraCommand.rotate => current,
      MapCameraCommand.reset => 1.0,
    }.clamp(1.0, _flatMaxScale);
    if (target == 1.0) {
      _flatView.value = Matrix4.identity();
      return;
    }
    final scene = _flatView.toScene(size.center(Offset.zero));
    _flatView.value = Matrix4.identity()
      ..translateByDouble(
        size.width / 2 - scene.dx * target,
        size.height / 2 - scene.dy * target,
        0,
        1,
      )
      ..scaleByDouble(target, target, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    if (!_canEmbed) return _buildFlatMap();
    final strings = context.localization;
    if (_failed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: widget.map),
          Text(strings.deliveryMapUnavailable, textAlign: TextAlign.center),
        ],
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          label: strings.deliveryMap3d,
          child: AndroidView(
            viewType: _channelName,
            layoutDirection: Directionality.of(context),
            creationParams: _scene,
            creationParamsCodec: const StandardMessageCodec(),
            onPlatformViewCreated: _viewCreated,
            gestureRecognizers: {
              Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
            },
          ),
        ),
        if (_ready)
          PositionedDirectional(
            end: 8.w,
            top: 8.h,
            child: MapCameraControls(
              onCommand: (command) => unawaited(
                _send('camera', switch (command) {
                  MapCameraCommand.zoomIn => 'in',
                  MapCameraCommand.zoomOut => 'out',
                  MapCameraCommand.rotate => 'right',
                  MapCameraCommand.reset => 'reset',
                }),
              ),
            ),
          ),
        if (!_ready)
          ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            child: Center(child: Text(strings.deliveryMapLoading)),
          ),
      ],
    );
  }
}
