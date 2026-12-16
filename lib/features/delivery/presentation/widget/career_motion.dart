import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'trials_dialog.dart';
import 'trials_effects.dart';

/// Whether motion should play in this context.
bool careerMotion(BuildContext context) =>
    !MediaQuery.disableAnimationsOf(context);

/// Eases its child in, delayed by [index] for a staggered list.
class PopIn extends StatefulWidget {
  const PopIn({
    super.key,
    required this.child,
    this.index = 0,
    this.from = const Offset(0, .12),
    this.scale = .94,
  });

  final Widget child;
  final int index;
  final Offset from;
  final double scale;

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _baseMs + widget.index * _staggerMs),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!careerMotion(context)) {
      _controller.value = 1;
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = math.min(.7, widget.index * _staggerMs / _durationMs);
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, 1, curve: _soft),
    );
    final fade = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, math.min(1, start + .45), curve: Curves.easeOut),
    );
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = curve.value;
        return Opacity(
          opacity: fade.value.clamp(0.0, 1.0),
          child: FractionalTranslation(
            translation: widget.from * (1 - t),
            child: Transform.scale(
              scale: widget.scale + (1 - widget.scale) * t,
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }

  static const _baseMs = 320;
  static const _staggerMs = 45;
  static const _soft = Cubic(.22, 1.1, .36, 1);

  double get _durationMs => (_baseMs + widget.index * _staggerMs).toDouble();
}

/// Counts a number up from its previous value with a little bounce.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    required this.builder,
    this.from,
  });

  final int value;
  final int? from;
  final Widget Function(BuildContext context, int value) builder;

  @override
  Widget build(BuildContext context) {
    if (!careerMotion(context)) return builder(context, value);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: (from ?? value).toDouble(), end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, shown, _) => builder(context, shown.round()),
    );
  }
}

/// Lands its child like a rubber stamp: big, then slammed into place.
class Stamp extends StatelessWidget {
  const Stamp({super.key, required this.child, this.delay = 0});

  final Widget child;
  final double delay;

  @override
  Widget build(BuildContext context) {
    if (!careerMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: (420 + delay * 1000).round()),
      builder: (context, raw, child) {
        final lead = delay / (.42 + delay);
        final t = raw <= lead
            ? 0.0
            : const Cubic(.3, 1.25, .5, 1).transform((raw - lead) / (1 - lead));
        return Opacity(
          opacity: (t * 3).clamp(0.0, 1.0),
          child: Transform.rotate(
            angle: (1 - t) * -.12,
            child: Transform.scale(scale: 1.5 - .5 * t, child: child),
          ),
        );
      },
      child: child,
    );
  }
}

/// Shakes its child once, like a building in a quake.
class Shake extends StatelessWidget {
  const Shake({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!careerMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      builder: (context, t, child) => Transform.translate(
        offset: Offset(math.sin(t * math.pi * 8) * 3 * (1 - t), 0),
        child: Transform.rotate(
          angle: math.sin(t * math.pi * 6) * .06 * (1 - t),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// A chunky raised slab: a coloured face sitting on a darker edge.
class Raised extends StatelessWidget {
  const Raised({
    super.key,
    required this.child,
    this.face = TrialsColors.mintLight,
    this.edge = TrialsColors.socketDeep,
    this.depth = 5,
    this.radius = 16,
    this.padding = const EdgeInsets.all(10),
    this.shadow = true,
  });

  final Widget child;
  final Color face;
  final Color edge;
  final double depth;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool shadow;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: edge,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: shadow
          ? const [
              BoxShadow(
                color: TrialsColors.shadow,
                offset: Offset(0, 6),
                blurRadius: 10,
              ),
            ]
          : null,
    ),
    child: Padding(
      padding: EdgeInsets.only(bottom: depth),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(face, TrialsColors.highlight, .45)!, face],
          ),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: edge, width: 2),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius - 2),
            border: Border(
              top: BorderSide(
                color: TrialsColors.highlight.withValues(alpha: .8),
                width: 2,
              ),
            ),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    ),
  );
}

/// A round 3D button that sinks into its edge when pressed.
class ChunkyRoundButton extends StatefulWidget {
  const ChunkyRoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.face = TrialsColors.gold,
    this.edge = TrialsColors.goldDeep,
    this.size = 44,
    this.badge = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color face;
  final Color edge;
  final double size;
  final bool badge;

  @override
  State<ChunkyRoundButton> createState() => _ChunkyRoundButtonState();
}

class _ChunkyRoundButtonState extends State<ChunkyRoundButton> {
  static const _depth = 5.0;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final sink = _down ? _depth - 1 : 0.0;
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        label: widget.tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: TrialSoundScope.tap(context, widget.onPressed),
          child: SizedBox(
            width: widget.size,
            height: widget.size + _depth,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: widget.size,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: widget.edge,
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(
                          color: TrialsColors.shadow,
                          offset: Offset(0, 3),
                          blurRadius: 5,
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 60),
                  left: 0,
                  right: 0,
                  top: sink,
                  height: widget.size,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        center: const Alignment(-.3, -.5),
                        colors: [
                          Color.lerp(widget.face, TrialsColors.highlight, .55)!,
                          widget.face,
                        ],
                      ),
                      border: Border.all(color: widget.edge, width: 2),
                    ),
                    child: Icon(
                      widget.icon,
                      color: TrialsColors.ink,
                      size: widget.size * .48,
                    ),
                  ),
                ),
                if (widget.badge)
                  Positioned(
                    right: -2,
                    top: sink - 2,
                    child: const PopIn(
                      scale: 0,
                      from: Offset.zero,
                      child: _AlertDot(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AlertDot extends StatelessWidget {
  const _AlertDot();

  @override
  Widget build(BuildContext context) => Container(
    width: 16,
    height: 16,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: TrialsColors.coral,
      shape: BoxShape.circle,
      border: Border.all(color: TrialsColors.cream, width: 2),
    ),
    child: const Text(
      '!',
      style: TextStyle(
        color: TrialsColors.cream,
        fontSize: 10,
        height: 1,
        fontWeight: FontWeight.w900,
      ),
    ),
  );
}

/// A glossy 3D progress bar sunk into a groove.
class ChunkyBar extends StatelessWidget {
  const ChunkyBar({
    super.key,
    required this.value,
    this.height = 12,
    this.fill = TrialsColors.gold,
  });

  final double value;
  final double height;
  final Color fill;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: value.clamp(0.0, 1.0)),
    duration: careerMotion(context)
        ? const Duration(milliseconds: 900)
        : Duration.zero,
    curve: Curves.easeOutCubic,
    builder: (context, shown, _) => Container(
      height: height,
      decoration: BoxDecoration(
        color: TrialsColors.ink,
        borderRadius: BorderRadius.circular(height),
        border: Border.all(color: TrialsColors.hudBorder, width: 1.5),
      ),
      padding: const EdgeInsets.all(1.5),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: shown,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(fill, TrialsColors.highlight, .6)!,
                  fill,
                  Color.lerp(fill, TrialsColors.goldShade, .5)!,
                ],
                stops: const [0, .45, 1],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Diagonal warning stripes, as on a road barrier.
class HazardStripes extends CustomPainter {
  const HazardStripes({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const step = 18.0;
    for (var x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawPath(
        Path()
          ..moveTo(x, size.height)
          ..lineTo(x + size.height, 0)
          ..lineTo(x + size.height + step / 2, 0)
          ..lineTo(x + step / 2, size.height)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(HazardStripes oldDelegate) => oldDelegate.color != color;
}

/// A pressable 3D tile that sinks into its edge; greyed out when disabled.
class ChunkyTile extends StatefulWidget {
  const ChunkyTile({
    super.key,
    required this.child,
    required this.onPressed,
    this.face = TrialsColors.cream,
    this.edge = TrialsColors.slabEdge,
    this.radius = 14,
    this.effect = TrialEffect.tap,
    this.depth = 5,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
  });

  final TrialEffect effect;
  final Widget child;
  final VoidCallback? onPressed;
  final Color face;
  final Color edge;
  final double radius;
  final double depth;
  final EdgeInsetsGeometry padding;

  @override
  State<ChunkyTile> createState() => _ChunkyTileState();
}

class _ChunkyTileState extends State<ChunkyTile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final sink = _down ? widget.depth - 1 : 0.0;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: TrialSoundScope.tap(
          context,
          widget.onPressed,
          effect: widget.effect,
        ),
        child: Padding(
          padding: EdgeInsets.only(top: sink),
          child: Raised(
            face: enabled ? widget.face : TrialsColors.hudBorder,
            edge: enabled ? widget.edge : TrialsColors.ink,
            radius: widget.radius,
            depth: widget.depth - sink,
            shadow: enabled && !_down,
            padding: widget.padding,
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: enabled ? TrialsColors.ink : TrialsColors.mint,
              ),
              child: IconTheme.merge(
                data: IconThemeData(
                  color: enabled ? TrialsColors.ink : TrialsColors.mint,
                ),
                child: Center(child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A coin bubble that pops up over the map for the player to tap.
class TipBubble extends StatelessWidget {
  const TipBubble({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => PopIn(
    scale: .4,
    from: const Offset(0, .6),
    child: Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    center: Alignment(-.35, -.4),
                    colors: [TrialsColors.goldLight, TrialsColors.goldDeep],
                  ),
                  border: Border.all(color: TrialsColors.creamLight, width: 3),
                  boxShadow: const [
                    BoxShadow(
                      color: TrialsColors.shadow,
                      offset: Offset(0, 4),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.monetization_on_rounded,
                  color: TrialsColors.creamLight,
                  size: 28,
                ),
              ),
              const SizedBox(height: 2),
              Raised(
                face: TrialsColors.ink,
                edge: TrialsColors.goldDeep,
                radius: 10,
                depth: 2,
                shadow: false,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: TrialsColors.goldLight,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The coins tipped so far in this level.
class TipTotal extends StatelessWidget {
  const TipTotal({super.key, required this.coins, required this.label});

  final int coins;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Stamp(
      key: ValueKey(coins),
      child: Raised(
        face: TrialsColors.gold,
        edge: TrialsColors.goldDeep,
        radius: 12,
        depth: 3,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.monetization_on_rounded,
              size: 16,
              color: TrialsColors.ink,
            ),
            const SizedBox(width: 3),
            Text(
              '+$coins',
              style: const TextStyle(
                color: TrialsColors.ink,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A chunky toggle that runs the clock one, two or three times as fast.
class SpeedButton extends StatelessWidget {
  const SpeedButton({
    super.key,
    required this.speed,
    required this.tooltip,
    required this.onPressed,
  });

  final int speed;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: SizedBox(
      width: 78,
      height: 46,
      child: ChunkyTile(
        radius: 23,
        face: speed > 1 ? TrialsColors.gold : TrialsColors.creamLight,
        edge: speed > 1 ? TrialsColors.goldDeep : TrialsColors.slabEdge,
        padding: EdgeInsets.zero,
        onPressed: onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              speed > 1 ? Icons.fast_forward_rounded : Icons.play_arrow_rounded,
              color: TrialsColors.ink,
              size: 22,
            ),
            Text(
              '×$speed',
              style: const TextStyle(
                color: TrialsColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
