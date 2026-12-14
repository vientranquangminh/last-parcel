import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Animated scene of a van dropping a parcel at a doorstep.
class ParcelDeliveryScene extends StatelessWidget {
  const ParcelDeliveryScene({super.key, required this.progress});

  final Animation<double> progress;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _ScenePainter(progress, Theme.of(context).colorScheme),
  );
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.progress, this.colors) : super(repaint: progress);

  static const _arrive = Interval(0, .4, curve: Curves.easeOutCubic);
  static const _leave = Interval(.8, 1, curve: Curves.easeInCubic);
  static const _throw = Interval(.42, .66, curve: Curves.easeInOut);
  static const _land = Interval(.66, .78);
  static const _badge = Interval(.7, .88, curve: Curves.elasticOut);

  final Animation<double> progress;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    final w = size.width;
    final h = size.height;
    final ground = h * .8;
    final edge = Paint()
      ..color = colors.inverseSurface
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * .014
      ..strokeJoin = StrokeJoin.round;

    _drawRoad(canvas, size, ground);
    _drawHouse(canvas, size, ground, edge);

    final vanWidth = w * .34;
    final vanHeight = h * .26;
    final wheel = h * .065;
    final vanX = t < .8
        ? _lerp(-vanWidth * 1.2, w * .12, _arrive.transform(t))
        : _lerp(w * .12, w * 1.15, _leave.transform(t));
    final moving = t < .4 || t > .8;
    if (moving) _drawSpeedLines(canvas, vanX, ground - vanHeight * .7, h);
    _drawVan(canvas, vanX, ground, vanWidth, vanHeight, wheel, edge);

    final parcel = h * .17;
    final start = Offset(
      w * .12 + vanWidth * .3,
      ground - wheel * .6 - vanHeight - parcel / 2,
    );
    final end = Offset(w * .67, ground - parcel / 2);
    if (t < .42) {
      _drawParcel(canvas, Offset(vanX + vanWidth * .3, start.dy), parcel, edge);
    } else if (t < .66) {
      final p = _throw.transform(t);
      final arc = math.sin(math.pi * p) * h * .32;
      _drawParcel(
        canvas,
        Offset.lerp(start, end, p)! - Offset(0, arc),
        parcel,
        edge,
        turn: p * math.pi * 2,
      );
    } else {
      final squash = math.sin(math.pi * _land.transform(t)) * .22;
      _drawParcel(
        canvas,
        end + Offset(0, parcel * squash / 2),
        parcel,
        edge,
        scaleX: 1 + squash,
        scaleY: 1 - squash,
      );
    }
    if (t > .7) {
      final pop = _badge.transform(t);
      _drawBadge(canvas, end - Offset(0, parcel * 1.25), h * .075 * pop);
    }
  }

  /// Draws the street with its lane dashes.
  void _drawRoad(Canvas canvas, Size size, double ground) {
    final road = Rect.fromLTRB(0, ground, size.width, size.height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(road, Radius.circular(size.height * .04)),
      Paint()..color = colors.inverseSurface,
    );
    final dash = size.width * .08;
    final paint = Paint()
      ..color = colors.secondaryContainer
      ..strokeWidth = size.height * .018
      ..strokeCap = StrokeCap.round;
    final y = road.center.dy;
    for (var x = dash / 2; x + dash < size.width; x += dash * 2) {
      canvas.drawLine(Offset(x, y), Offset(x + dash, y), paint);
    }
  }

  /// Draws the customer's house on the right of the street.
  void _drawHouse(Canvas canvas, Size size, double ground, Paint edge) {
    final w = size.width;
    final h = size.height;
    final body = Rect.fromLTRB(w * .76, ground - h * .36, w * .97, ground);
    canvas
      ..drawRect(body, Paint()..color = colors.primaryContainer)
      ..drawRect(body, edge);
    final roof = Path()
      ..moveTo(body.left - w * .03, body.top)
      ..lineTo(body.center.dx, body.top - h * .2)
      ..lineTo(body.right + w * .03, body.top)
      ..close();
    canvas
      ..drawPath(roof, Paint()..color = colors.primary)
      ..drawPath(roof, edge);
    final door = Rect.fromLTRB(
      body.center.dx - w * .03,
      ground - h * .2,
      body.center.dx + w * .03,
      ground,
    );
    canvas
      ..drawRect(door, Paint()..color = colors.secondaryContainer)
      ..drawRect(door, edge);
  }

  /// Draws short trails behind the van to show speed.
  void _drawSpeedLines(Canvas canvas, double x, double y, double h) {
    final paint = Paint()
      ..color = colors.outline
      ..strokeWidth = h * .014
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final dy = y + i * h * .07;
      final length = h * (.16 - i * .03);
      canvas.drawLine(
        Offset(x - h * .05 - length, dy),
        Offset(x - h * .05, dy),
        paint,
      );
    }
  }

  /// Draws the delivery van with its wheels turned by the distance travelled.
  void _drawVan(
    Canvas canvas,
    double x,
    double ground,
    double width,
    double height,
    double wheel,
    Paint edge,
  ) {
    final bottom = ground - wheel * .6;
    final body = Paint()..color = colors.secondaryContainer;
    final cargo = RRect.fromLTRBR(
      x,
      bottom - height,
      x + width * .68,
      bottom,
      Radius.circular(height * .12),
    );
    final cab = RRect.fromLTRBAndCorners(
      x + width * .64,
      bottom - height * .72,
      x + width,
      bottom,
      topRight: Radius.circular(height * .3),
      topLeft: Radius.circular(height * .08),
      bottomRight: Radius.circular(height * .08),
    );
    canvas
      ..drawRRect(cab, body)
      ..drawRRect(cab, edge)
      ..drawRRect(cargo, body)
      ..drawRRect(cargo, edge);
    final window = RRect.fromLTRBAndCorners(
      x + width * .74,
      bottom - height * .62,
      x + width * .93,
      bottom - height * .36,
      topRight: Radius.circular(height * .18),
      topLeft: Radius.circular(height * .04),
      bottomLeft: Radius.circular(height * .04),
      bottomRight: Radius.circular(height * .04),
    );
    canvas
      ..drawRRect(window, Paint()..color = colors.surface)
      ..drawRRect(window, edge);
    final stripe = Paint()
      ..color = colors.primary
      ..strokeWidth = height * .1;
    canvas.drawLine(
      Offset(x + width * .06, bottom - height * .4),
      Offset(x + width * .62, bottom - height * .4),
      stripe,
    );
    final turn = x / wheel;
    for (final cx in [x + width * .2, x + width * .8]) {
      final centre = Offset(cx, ground - wheel);
      canvas
        ..drawCircle(centre, wheel, Paint()..color = colors.inverseSurface)
        ..drawCircle(centre, wheel * .45, Paint()..color = colors.surface);
      final spoke = Offset(math.cos(turn), math.sin(turn)) * wheel * .45;
      canvas.drawLine(
        centre - spoke,
        centre + spoke,
        Paint()
          ..color = colors.inverseSurface
          ..strokeWidth = wheel * .2,
      );
    }
  }

  /// Draws a taped cardboard parcel centred on [centre].
  void _drawParcel(
    Canvas canvas,
    Offset centre,
    double side,
    Paint edge, {
    double turn = 0,
    double scaleX = 1,
    double scaleY = 1,
  }) {
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(turn)
      ..scale(scaleX, scaleY);
    final box = Rect.fromCenter(center: Offset.zero, width: side, height: side);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(box, Radius.circular(side * .1)),
        Paint()..color = colors.outlineVariant,
      )
      ..drawRect(
        Rect.fromCenter(center: Offset.zero, width: side * .22, height: side),
        Paint()..color = colors.secondaryContainer,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(box, Radius.circular(side * .1)),
        edge,
      )
      ..restore();
  }

  /// Draws the delivered check badge with [radius].
  void _drawBadge(Canvas canvas, Offset centre, double radius) {
    if (radius <= 0) return;
    canvas.drawCircle(centre, radius, Paint()..color = colors.primary);
    final tick = Path()
      ..moveTo(centre.dx - radius * .45, centre.dy)
      ..lineTo(centre.dx - radius * .1, centre.dy + radius * .35)
      ..lineTo(centre.dx + radius * .5, centre.dy - radius * .35);
    canvas.drawPath(
      tick,
      Paint()
        ..color = colors.onPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * .28
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  /// Returns the value between [a] and [b] at [t].
  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  bool shouldRepaint(_ScenePainter oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.progress != progress;
}
