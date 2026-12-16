import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import 'trials_dialog.dart';
import 'trials_effects.dart';

enum TrialResultAction { replay, next }

/// The level-clear card: a raised slab with a ribbon, spinning 3D stars and chunky buttons.
class TrialsResultDialog extends StatefulWidget {
  const TrialsResultDialog({
    super.key,
    required this.level,
    required this.stars,
    required this.seconds,
    required this.onTime,
    required this.parcels,
    required this.hasNext,
    this.parSeconds,
    this.newBest = false,
    this.extra,
  });

  final int level;
  final int stars;
  final int seconds;
  final int onTime;
  final int parcels;
  final bool hasNext;
  final int? parSeconds;
  final bool newBest;
  final Widget? extra;

  @override
  State<TrialsResultDialog> createState() => _TrialsResultDialogState();
}

class _TrialsResultDialogState extends State<TrialsResultDialog>
    with TickerProviderStateMixin {
  late final _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1540),
  );
  late final _confetti = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _show.value = 1;
      _confetti.value = 1;
    } else if (_show.isDismissed) {
      _show.forward();
      _confetti.forward();
    }
  }

  @override
  void dispose() {
    _show.dispose();
    _confetti.dispose();
    super.dispose();
  }

  bool get _medal =>
      widget.parSeconds != null &&
      widget.onTime == widget.parcels &&
      widget.seconds <= widget.parSeconds!;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    return Dialog(
      key: const ValueKey('trial-result-dialog'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      constraints: const BoxConstraints(maxWidth: 440),
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: AnimatedBuilder(
        animation: Listenable.merge([_show, _confetti]),
        builder: (context, _) {
          final time = _show.value;
          final enter = Curves.easeOutBack.transform(
            (time / .3).clamp(0.0, 1.0),
          );
          final tilt =
              (1 - Curves.easeOut.transform((time / .3).clamp(0.0, 1.0))) * .9;
          final stats = Curves.easeOutCubic.transform(
            ((time - .42) / .46).clamp(0.0, 1.0),
          );
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0016)
              ..rotateX(tilt)
              ..scaleByDouble(.6 + .4 * enter, .6 + .4 * enter, 1, 1),
            child: Opacity(
              opacity: (time / .12).clamp(0.0, 1.0),
              child: _Slab(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _ConfettiPainter(
                            progress: _confetti.value,
                            active:
                                widget.stars > 0 &&
                                !MediaQuery.disableAnimationsOf(context),
                          ),
                        ),
                      ),
                    ),
                    SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Ribbon(
                            title: strings.trialClear,
                            level: strings.trialLevel(widget.level),
                          ),
                          Semantics(
                            label: strings.trialStars(widget.stars),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final size = math.min(
                                  58.0,
                                  constraints.maxWidth / 4.6,
                                );
                                return Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (widget.stars > 0)
                                      Positioned.fill(
                                        child: CustomPaint(
                                          painter: _SunburstPainter(
                                            turn: _confetti.value,
                                            strength: ((time - .06) / .3).clamp(
                                              0.0,
                                              1.0,
                                            ),
                                          ),
                                        ),
                                      ),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        for (var index = 0; index < 3; index++)
                                          _StarAward(
                                            index: index,
                                            size: index == 1
                                                ? size * 1.22
                                                : size,
                                            lift: index == 1 ? size * .16 : 0,
                                            reveal: index < widget.stars
                                                ? ((time - .06 - index * .20) /
                                                          .34)
                                                      .clamp(0.0, 1.0)
                                                : 0,
                                          ),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 5),
                          Transform.translate(
                            offset: Offset(0, (1 - stats) * 12),
                            child: Opacity(
                              opacity: stats,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _ResultStat(
                                      icon: Icons.timer_rounded,
                                      label: strings.trialElapsedLabel,
                                      value: strings.trialElapsedSeconds(
                                        (widget.seconds * stats).round(),
                                      ),
                                      badge: widget.newBest && stats >= 1
                                          ? strings.trialNewBest
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _ResultStat(
                                      icon: Icons.inventory_2_rounded,
                                      label: strings.trialOnTimeLabel,
                                      value:
                                          '${(widget.onTime * stats).round()}/${widget.parcels}',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (widget.parSeconds case final par?)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: _MedalStrip(
                                earned: _medal,
                                reveal: ((time - .8) / .2).clamp(0.0, 1.0),
                                label: _medal
                                    ? strings.trialMedalEarned
                                    : strings.trialMedalGoal(par),
                              ),
                            ),
                          if (widget.extra case final extra?)
                            Opacity(opacity: stats, child: extra),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: ChunkyButton(
                                  key: const ValueKey('trial-result-replay'),
                                  label: strings.trialReplay,
                                  icon: Icons.replay_rounded,
                                  face: TrialsColors.mint,
                                  edge: TrialsColors.tealDeep,
                                  onPressed: () =>
                                      Navigator.of(context)
                                          .pop(TrialResultAction.replay),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ChunkyButton(
                                  key: const ValueKey('trial-result-next'),
                                  label: widget.hasNext
                                      ? strings.trialNext
                                      : strings.trialLevels,
                                  icon: widget.hasNext
                                      ? Icons.arrow_forward_rounded
                                      : Icons.grid_view_rounded,
                                  face: TrialsColors.gold,
                                  edge: TrialsColors.goldDeep,
                                  onPressed: () =>
                                      Navigator.of(context)
                                          .pop(TrialResultAction.next),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    PositionedDirectional(
                      top: 6,
                      end: 6,
                      child: _RoundClose(
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Slab extends StatelessWidget {
  const _Slab({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: TrialsColors.slabEdge,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: TrialsColors.shadow,
            offset: Offset(0, 14),
            blurRadius: 22,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [TrialsColors.creamLight, TrialsColors.cream],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: TrialsColors.slabEdge, width: 2.5),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(21),
              border: const Border(
                top: BorderSide(color: TrialsColors.highlight, width: 3),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(21),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

class _Ribbon extends StatelessWidget {
  const _Ribbon({required this.title, required this.level});

  final String title;
  final String level;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      CustomPaint(
        painter: const _RibbonPainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(38, 4, 38, 9),
          child: Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: TrialsColors.creamLight,
              fontSize: 19,
              fontWeight: FontWeight.w900,
              shadows: [
                for (var step = 0; step < 8; step++)
                  Shadow(
                    color: TrialsColors.goldShade,
                    offset: Offset.fromDirection(step * math.pi / 4, 1.6),
                  ),
                const Shadow(
                  color: TrialsColors.goldShade,
                  offset: Offset(0, 3),
                ),
              ],
            ),
          ),
        ),
      ),
      Transform.translate(
        offset: const Offset(0, -4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: TrialsColors.ink,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            child: Text(
              level,
              style: const TextStyle(
                color: TrialsColors.mint,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const fold = 14.0;
    const tail = 26.0;
    final paint = Paint()..color = TrialsColors.goldShade;
    for (final side in [-1.0, 1.0]) {
      final edge = side < 0 ? 0.0 : w;
      final inner = edge - side * tail;
      canvas
        ..drawPath(
          Path()
            ..moveTo(inner, 6)
            ..lineTo(edge + side * 6, 6)
            ..lineTo(edge - side * 4, h / 2 + 3)
            ..lineTo(edge + side * 6, h)
            ..lineTo(inner, h)
            ..close(),
          paint..color = TrialsColors.goldDeep,
        )
        ..drawPath(
          Path()
            ..moveTo(inner, h - 4)
            ..lineTo(inner + side * fold, h - 4)
            ..lineTo(inner, h + 3)
            ..close(),
          paint..color = TrialsColors.goldShade,
        );
    }
    final band = RRect.fromLTRBR(
      tail - 8,
      0,
      w - tail + 8,
      h - 4,
      const Radius.circular(8),
    );
    canvas
      ..drawRRect(
        band.shift(const Offset(0, 4)),
        paint..color = TrialsColors.goldShade,
      )
      ..drawRRect(
        band,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [TrialsColors.goldLight, TrialsColors.gold],
          ).createShader(band.outerRect),
      )
      ..drawLine(
        Offset(band.left + 10, 3),
        Offset(band.right - 10, 3),
        Paint()
          ..color = TrialsColors.highlight
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
  }

  @override
  bool shouldRepaint(_RibbonPainter oldDelegate) => false;
}

class _MedalStrip extends StatelessWidget {
  const _MedalStrip({
    required this.earned,
    required this.reveal,
    required this.label,
  });

  final bool earned;
  final double reveal;
  final String label;

  @override
  Widget build(BuildContext context) {
    final pop = earned ? Curves.elasticOut.transform(reveal) : reveal;
    return Opacity(
      opacity: reveal,
      child: Row(
        key: ValueKey(earned ? 'trial-result-medal' : 'trial-result-par'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Transform.scale(
            scale: .4 + .6 * pop,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: earned
                    ? const RadialGradient(
                        center: Alignment(-.3, -.4),
                        colors: [TrialsColors.goldLight, TrialsColors.goldDeep],
                      )
                    : null,
                color: earned ? null : TrialsColors.socket,
                border: Border.all(
                  color: earned
                      ? TrialsColors.goldShade
                      : TrialsColors.socketDeep,
                  width: 2,
                ),
                boxShadow: earned
                    ? const [
                        BoxShadow(
                          color: TrialsColors.goldShade,
                          offset: Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                Icons.bolt_rounded,
                size: 15,
                color: earned ? TrialsColors.ink : TrialsColors.inkSoft,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: earned ? TrialsColors.goldShade : TrialsColors.inkSoft,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultStat extends StatelessWidget {
  const _ResultStat({
    required this.icon,
    required this.label,
    required this.value,
    this.badge,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? badge;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: TrialsColors.tealDeep,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [TrialsColors.mintLight, TrialsColors.mint],
              ),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: TrialsColors.tealDeep, size: 22),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          value,
                          style: const TextStyle(
                            color: TrialsColors.ink,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: TrialsColors.inkSoft,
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
        ),
      ),
      if (badge case final text?)
        PositionedDirectional(
          top: -9,
          end: -4,
          child: DecoratedBox(
            key: const ValueKey('trial-result-new-best'),
            decoration: BoxDecoration(
              color: TrialsColors.gold,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: TrialsColors.goldDeep, width: 1.5),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              child: Text(
                text,
                style: const TextStyle(
                  color: TrialsColors.ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// A raised button with a darker ledge that sinks when pressed.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.icon,
    required this.face,
    required this.edge,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color face;
  final Color edge;
  final VoidCallback? onPressed;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  static const _depth = 5.0;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final face = enabled ? widget.face : TrialsColors.socket;
    final edge = enabled ? widget.edge : TrialsColors.socketDeep;
    return _buildButton(face, edge, enabled);
  }

  Widget _buildButton(Color face, Color edge, bool enabled) => Semantics(
    button: true,
    enabled: enabled,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTap: TrialSoundScope.tap(context, widget.onPressed),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: EdgeInsets.only(top: _down ? _depth - 1 : 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: edge,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: EdgeInsets.only(bottom: _down ? 1 : _depth),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.lerp(face, TrialsColors.highlight, .35)!,
                      face,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: edge, width: 1.5),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        widget.icon,
                        color: enabled
                            ? TrialsColors.ink
                            : TrialsColors.inkSoft,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          widget.label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: enabled
                                ? TrialsColors.ink
                                : TrialsColors.inkSoft,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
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
  );
}

class _RoundClose extends StatelessWidget {
  const _RoundClose({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: MaterialLocalizations.of(context).closeButtonLabel,
    child: Semantics(
      button: true,
      label: MaterialLocalizations.of(context).closeButtonLabel,
      child: GestureDetector(
        onTap: TrialSoundScope.tap(context, onPressed),
        child: Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            color: TrialsColors.ink,
            shape: BoxShape.circle,
            border: Border(
              bottom: BorderSide(color: TrialsColors.slabEdge, width: 3),
            ),
          ),
          child: const Icon(
            Icons.close_rounded,
            color: TrialsColors.cream,
            size: 18,
          ),
        ),
      ),
    ),
  );
}

class _StarAward extends StatelessWidget {
  const _StarAward({
    required this.index,
    required this.size,
    required this.lift,
    required this.reveal,
  });

  final int index;
  final double size;
  final double lift;
  final double reveal;

  @override
  Widget build(BuildContext context) {
    final earned = reveal > 0;
    final jump = Curves.easeOutBack.transform((reveal * 1.7).clamp(0.0, 1.0));
    final flight = Curves.easeOut.transform((reveal * 2).clamp(0.0, 1.0));
    final spin = (1 - Curves.easeOutCubic.transform(reveal)) * math.pi * 2;
    return Padding(
      padding: EdgeInsets.only(bottom: lift),
      child: SizedBox(
        width: size * 1.12,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size.square(size * .86),
              painter: const _Star3DPainter(empty: true),
            ),
            if (earned) ...[
              if (reveal < 1)
                CustomPaint(
                  size: Size.square(size),
                  painter: _StarBurst(progress: reveal, index: index),
                ),
              Transform.translate(
                offset: Offset(0, -(1 - flight) * size * .6),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .002)
                    ..rotateY(spin)
                    ..scaleByDouble(jump, jump, 1, 1),
                  child: CustomPaint(
                    key: ValueKey('trial-result-star-${index + 1}'),
                    size: Size.square(size * .86),
                    painter: const _Star3DPainter(empty: false),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Star3DPainter extends CustomPainter {
  const _Star3DPainter({required this.empty});

  final bool empty;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = size.width * .5;
    final inner = outer * .48;
    Offset at(int k, double radius, [Offset shift = Offset.zero]) {
      final angle = -math.pi / 2 + k * math.pi / 5;
      return c + shift + Offset(math.cos(angle), math.sin(angle)) * radius;
    }

    Path star([Offset shift = Offset.zero, double scale = 1]) {
      final path = Path()
        ..moveTo(
          at(0, outer * scale, shift).dx,
          at(0, outer * scale, shift).dy,
        );
      for (var k = 1; k < 10; k++) {
        final p = at(k, (k.isEven ? outer : inner) * scale, shift);
        path.lineTo(p.dx, p.dy);
      }
      return path..close();
    }

    if (empty) {
      canvas
        ..drawPath(
          star(const Offset(0, 2)),
          Paint()..color = TrialsColors.highlight,
        )
        ..drawPath(star(), Paint()..color = TrialsColors.socket)
        ..drawPath(
          star(const Offset(0, 1.5), .86),
          Paint()..color = TrialsColors.socketDeep,
        );
      return;
    }
    canvas.drawPath(
      star(Offset(0, size.height * .08)),
      Paint()..color = TrialsColors.goldShade,
    );
    for (var k = 0; k < 10; k++) {
      final a = at(k, k.isEven ? outer : inner);
      final b = at(k + 1, (k + 1).isEven ? outer : inner);
      final light = k.isEven ^ (k < 5);
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy)
          ..close(),
        Paint()..color = light ? TrialsColors.goldLight : TrialsColors.starGold,
      );
    }
    canvas
      ..drawPath(
        star(),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * .035
          ..strokeJoin = StrokeJoin.round
          ..color = TrialsColors.goldShade,
      )
      ..drawOval(
        Rect.fromCenter(
          center: c + Offset(-outer * .18, -outer * .3),
          width: outer * .28,
          height: outer * .14,
        ),
        Paint()..color = TrialsColors.highlight.withValues(alpha: .85),
      );
  }

  @override
  bool shouldRepaint(_Star3DPainter oldDelegate) => oldDelegate.empty != empty;
}

class _SunburstPainter extends CustomPainter {
  const _SunburstPainter({required this.turn, required this.strength});

  final double turn;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0) return;
    final c = size.center(Offset.zero);
    final radius = size.longestSide * .55;
    final paint = Paint()
      ..color = TrialsColors.gold.withValues(alpha: .22 * strength);
    for (var ray = 0; ray < 12; ray++) {
      final angle = ray * math.pi / 6 + turn * math.pi / 3;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(
            c.dx + math.cos(angle - .11) * radius,
            c.dy + math.sin(angle - .11) * radius,
          )
          ..lineTo(
            c.dx + math.cos(angle + .11) * radius,
            c.dy + math.sin(angle + .11) * radius,
          )
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SunburstPainter oldDelegate) =>
      oldDelegate.turn != turn || oldDelegate.strength != strength;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({required this.progress, required this.active});

  final double progress;
  final bool active;

  static const _colors = [
    TrialsColors.gold,
    TrialsColors.tealDeep,
    TrialsColors.coral,
    TrialsColors.mint,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (!active || progress <= .15 || progress >= 1) return;
    final time = (progress - .15) / .85;
    final random = math.Random(7);
    final paint = Paint();
    for (var piece = 0; piece < 34; piece++) {
      final x = random.nextDouble() * size.width;
      final delay = random.nextDouble() * .35;
      final fall = ((time - delay) / (1 - delay)).clamp(0.0, 1.0);
      if (fall <= 0) continue;
      final sway = math.sin((fall * 3 + piece) * math.pi) * 10;
      final y = -12 + fall * (size.height + 24);
      final flip = math.cos((fall * 6 + piece) * math.pi);
      paint.color = _colors[piece % _colors.length].withValues(
        alpha: (1 - fall) * .95,
      );
      canvas
        ..save()
        ..translate(x + sway, y)
        ..rotate(fall * 6 + piece)
        ..drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: 7 * flip.abs() + 1,
            height: 4,
          ),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

class _StarBurst extends CustomPainter {
  const _StarBurst({required this.progress, required this.index});

  final double progress;
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final spread = Curves.easeOutCubic.transform(progress);
    final alpha = (1 - progress) * .88;
    final paint = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = TrialsColors.gold.withValues(alpha: alpha);
    canvas.drawCircle(
      c,
      size.width * (.20 + .26 * spread),
      paint..style = PaintingStyle.stroke,
    );
    const colors = [
      TrialsColors.coral,
      TrialsColors.tealDeep,
      TrialsColors.goldDeep,
    ];
    for (var ray = 0; ray < 10; ray++) {
      final angle = ray * math.pi / 5 + index * .22;
      final axis = Offset(math.cos(angle), math.sin(angle));
      final tip = c + axis * size.width * (.30 + spread * .18);
      paint
        ..color = colors[(ray + index) % colors.length].withValues(alpha: alpha)
        ..style = PaintingStyle.fill;
      if (ray.isEven) {
        canvas.drawCircle(tip, 2.5 - progress * 1.25, paint);
      } else {
        canvas.drawLine(tip, tip - axis * 5 * (1 - progress), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_StarBurst oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.index != index;
}
