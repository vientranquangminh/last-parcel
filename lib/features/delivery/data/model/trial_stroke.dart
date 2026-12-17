part of 'delivery_trial.dart';

typedef TrialRoutePoint = ({num x, num y});

double _distance(TrialRoutePoint a, TrialRoutePoint b) =>
    math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));

TrialRoutePoint _lerpPoint(TrialRoutePoint a, TrialRoutePoint b, double t) =>
    (x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t);

class _StrokePiece {
  const _StrokePiece(this.road, this.start, this.end, this.checkpoint);

  final RoadEdge road;
  final TrialRoutePoint start;
  final TrialRoutePoint end;
  final String? checkpoint;
}

/// A section of the actual stroke on one road, ending at a checkpoint or turn.
class TrialStrokeEdge extends RoadEdge {
  TrialStrokeEdge._(
    this.road,
    List<TrialRoutePoint> samples,
    this.checkpoint, {
    required this.entersRoad,
  }) : points = List.unmodifiable(samples),
       super(
         id: road.id,
         from: road.from,
         to: road.to,
         distanceMeters: _arcLengths(samples).last * _metersPerMapUnit,
         baseSpeedKph: road.baseSpeedKph,
         trafficMultiplier: road.trafficMultiplier,
         isRough: road.isRough,
       );

  final RoadEdge road;
  final List<TrialRoutePoint> points;
  final String? checkpoint;
  final bool entersRoad;
  late final List<double> _lengths = _arcLengths(points);

  static List<double> _arcLengths(List<TrialRoutePoint> points) {
    final lengths = [0.0];
    for (var i = 1; i < points.length; i++) {
      lengths.add(lengths.last + _distance(points[i - 1], points[i]));
    }
    return lengths;
  }

  double get mapLength => _lengths.last;

  double fractionAt(int index) => _lengths[index] / _lengths.last;

  TrialRoutePoint pointAt(double fraction) {
    final position = fraction.clamp(0.0, 1.0) * _lengths.last;
    for (var i = 1; i < points.length; i++) {
      if (position <= _lengths[i]) {
        return _lerpPoint(
          points[i - 1],
          points[i],
          (position - _lengths[i - 1]) / (_lengths[i] - _lengths[i - 1]),
        );
      }
    }
    return points.last;
  }

  @override
  List<Object> get props => [...super.props, points, checkpoint ?? ''];
}

class _TrialStroke {
  _TrialStroke(this.level);

  final DeliveryTrial level;
  final _pieces = <_StrokePiece>[];
  final _starts = <int>[];
  late final _roads = level.graph.edges
      .where((road) => road.from.compareTo(road.to) < 0)
      .toList();
  late final _checkpoints = [trialDepot, ...level.parcels.map((e) => e.id)];

  TrialRoutePoint get end =>
      _pieces.lastOrNull?.end ?? level.points[trialDepot]!;
  bool get isEmpty => _pieces.isEmpty;

  void begin() {
    if (_starts.lastOrNull != _pieces.length) _starts.add(_pieces.length);
  }

  ({bool accepted, bool changed}) add(
    TrialRoutePoint point, {
    bool softenCorner = false,
  }) {
    final from = end;
    final distance = _distance(from, point);
    if (!distance.isFinite) return (accepted: false, changed: false);
    if (distance < .015) return (accepted: true, changed: false);
    if ((softenCorner ? _nearbyCorner(end, point) : null) case final corner?) {
      final approach = add(corner);
      final exit = add(point);
      return (
        accepted: approach.accepted && exit.accepted,
        changed: approach.changed || exit.changed,
      );
    }
    var last = from;
    var checkpoint = _checkpointAt(from);
    var road = _pieces.lastOrNull?.road;
    final additions = <_StrokePiece>[];
    final samples = (distance / .12).ceil();
    var accepted = true;
    for (var index = 1; index <= samples; index++) {
      final next = index == samples
          ? point
          : _lerpPoint(from, point, index / samples);
      final corridor = _roadAt(_lerpPoint(last, next, .5), road);
      if (corridor == null || _roadAt(next, corridor) == null) {
        accepted = false;
        break;
      }
      final nextCheckpoint = _checkpointAt(next);
      final arriving = nextCheckpoint == checkpoint ? null : nextCheckpoint;
      // The samples on one pointer move are collinear. Keep bends reported
      // by the device, plus boundaries needed for timing and game rules.
      if (additions.lastOrNull case final piece?
          when piece.road == corridor && piece.checkpoint == null) {
        additions[additions.length - 1] = _StrokePiece(
          corridor,
          piece.start,
          next,
          arriving,
        );
      } else {
        additions.add(_StrokePiece(corridor, last, next, arriving));
      }
      last = next;
      road = corridor;
      checkpoint = nextCheckpoint;
    }
    if (additions.isNotEmpty) {
      if (_starts.isEmpty) begin();
      _pieces.addAll(additions);
    }
    return (accepted: accepted, changed: additions.isNotEmpty);
  }

  // Recover a coalesced touch event at a tight turn. Both reported positions
  // must be near a shared junction, and both legs must fit the road surface.
  TrialRoutePoint? _nearbyCorner(TrialRoutePoint from, TrialRoutePoint to) {
    final incoming = _roadAt(from, _pieces.lastOrNull?.road);
    final outgoing = _roadAt(to, incoming);
    if (incoming == null || outgoing == null || incoming == outgoing) {
      return null;
    }
    final junction = [
      incoming.from,
      incoming.to,
    ].where((id) => id == outgoing.from || id == outgoing.to).firstOrNull;
    if (junction == null) return null;
    final corner = level.points[junction]!;
    if (_distance(from, corner) > 2.4 ||
        _distance(corner, to) > 2.4 ||
        _fitsRoad(from, to)) {
      return null;
    }
    return _fitsRoad(from, corner) && _fitsRoad(corner, to) ? corner : null;
  }

  bool _fitsRoad(TrialRoutePoint from, TrialRoutePoint to) {
    final samples = (_distance(from, to) / .12).ceil();
    for (var i = 1; i <= samples; i++) {
      if (_roadAt(_lerpPoint(from, to, i / samples), null) == null) {
        return false;
      }
    }
    return true;
  }

  String? _checkpointAt(TrialRoutePoint point) => _checkpoints
      .where((id) => _distance(point, level.points[id]!) <= .85)
      .firstOrNull;

  RoadEdge? _roadAt(TrialRoutePoint point, RoadEdge? previous) {
    RoadEdge? best;
    var distance = .83;
    for (final road in _roads) {
      final a = level.points[road.from]!;
      final b = level.points[road.to]!;
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      final relativeX = point.x - a.x;
      final relativeY = point.y - a.y;
      final projection =
          ((relativeX * dx + relativeY * dy) / (dx * dx + dy * dy)).clamp(
            0.0,
            1.0,
          );
      final gap = _distance(point, _lerpPoint(a, b, projection));
      if (gap > distance || (gap == distance && best == previous)) continue;
      best = road;
      distance = gap;
    }
    return best;
  }

  void undo({required bool all}) {
    while (_starts.lastOrNull == _pieces.length) {
      _starts.removeLast();
    }
    if (all) {
      _pieces.clear();
      _starts.clear();
    } else if (_starts.isNotEmpty) {
      _pieces.removeRange(_starts.removeLast(), _pieces.length);
    }
  }

  List<TrialStrokeEdge> get sections {
    final result = <TrialStrokeEdge>[];
    for (var start = 0; start < _pieces.length;) {
      final first = _pieces[start];
      final points = [first.start, first.end];
      var last = first;
      var end = start + 1;
      while (end < _pieces.length &&
          last.checkpoint == null &&
          _pieces[end].road == first.road) {
        last = _pieces[end++];
        points.add(last.end);
      }
      result.add(
        TrialStrokeEdge._(
          first.road,
          points,
          last.checkpoint,
          entersRoad: start == 0 || _pieces[start - 1].road != first.road,
        ),
      );
      start = end;
    }
    return result;
  }
}
