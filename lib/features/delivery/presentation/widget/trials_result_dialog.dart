import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import 'trials_dialog.dart';

enum TrialResultAction { replay, next }

class TrialsResultDialog extends StatefulWidget {
  const TrialsResultDialog({
    super.key,
    required this.level,
    required this.stars,
    required this.seconds,
    required this.onTime,
    required this.parcels,
    required this.hasNext,
  });

  final int level;
  final int stars;
  final int seconds;
  final int onTime;
  final int parcels;
  final bool hasNext;

  @override
  State<TrialsResultDialog> createState() => _TrialsResultDialogState();
}

class _TrialsResultDialogState extends State<TrialsResultDialog>
    with SingleTickerProviderStateMixin {
  late final _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1540),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _show.value = 1;
    } else if (_show.isDismissed) {
      _show.forward();
    }
  }

  @override
  void dispose() {
    _show.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    return TrialsDialog(
      key: const ValueKey('trial-result-dialog'),
      title: strings.trialClear,
      subtitle: strings.trialLevel(widget.level),
      icon: Icons.emoji_events_rounded,
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('trial-result-replay'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: TrialsColors.ink,
                  side: const BorderSide(color: Color(0xff728a73)),
                ),
                onPressed: () =>
                    Navigator.of(context).pop(TrialResultAction.replay),
                child: Text(strings.trialReplay, textAlign: TextAlign.center),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                key: const ValueKey('trial-result-next'),
                style: FilledButton.styleFrom(
                  backgroundColor: TrialsColors.gold,
                  foregroundColor: TrialsColors.ink,
                ),
                onPressed: () =>
                    Navigator.of(context).pop(TrialResultAction.next),
                child: Text(
                  widget.hasNext ? strings.trialNext : strings.trialLevels,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 8),
        child: AnimatedBuilder(
          animation: _show,
          builder: (context, _) {
            final time = _show.value;
            final stats = Curves.easeOutCubic.transform(
              ((time - .42) / .46).clamp(0.0, 1.0),
            );
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  label: strings.trialStars(widget.stars),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size = math.min(77.0, constraints.maxWidth / 4);
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var index = 0; index < 3; index++)
                            _StarAward(
                              index: index,
                              size: size,
                              reveal: index < widget.stars
                                  ? ((time - .06 - index * .20) / .34).clamp(
                                      0.0,
                                      1.0,
                                    )
                                  : 0,
                            ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 5),
                Transform.translate(
                  offset: Offset(0, (1 - stats) * 10),
                  child: Opacity(
                    opacity: stats,
                    child: Row(
                      children: [
                        Expanded(
                          child: _ResultStat(
                            label: strings.trialElapsedLabel,
                            value: strings.trialElapsedSeconds(
                              (widget.seconds * stats).round(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ResultStat(
                            label: strings.trialOnTimeLabel,
                            value:
                                '${(widget.onTime * stats).round()}/${widget.parcels}',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ResultStat extends StatelessWidget {
  const _ResultStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: TrialsColors.mint,
      borderRadius: BorderRadius.circular(11),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: Column(
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: TrialsColors.ink,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xff3c5f52),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}

class _StarAward extends StatelessWidget {
  const _StarAward({
    required this.index,
    required this.size,
    required this.reveal,
  });

  final int index;
  final double size;
  final double reveal;

  @override
  Widget build(BuildContext context) {
    final earned = reveal > 0;
    final jump = Curves.easeOutBack.transform((reveal * 1.7).clamp(0.0, 1.0));
    final flight = Curves.easeOut.transform((reveal * 2).clamp(0.0, 1.0));
    return SizedBox(
      width: size * 1.15,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (!earned)
            Icon(
              Icons.star_outline_rounded,
              color: const Color(0xff967e59),
              size: size * .59,
            ),
          if (earned) ...[
            if (reveal < 1)
              CustomPaint(
                size: Size.square(size),
                painter: _StarBurst(progress: reveal, index: index),
              ),
            Transform.translate(
              offset: Offset(0, (1 - flight) * size * .29),
              child: Transform.scale(
                scale: jump,
                child: Icon(
                  Icons.star_rounded,
                  key: ValueKey('trial-result-star-${index + 1}'),
                  size: size * .72,
                  color: const Color(0xffe39b2d),
                  shadows: const [
                    Shadow(
                      color: Color(0x55a65c1e),
                      offset: Offset(0, 3),
                      blurRadius: 5,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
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
    const colors = [Color(0xffe68d38), Color(0xff407d6f), Color(0xffb97947)];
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
