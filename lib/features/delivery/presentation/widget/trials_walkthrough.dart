import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import 'career_motion.dart';
import 'trials_dialog.dart';
import 'trials_effects.dart';

enum TrialGuideStep { parcel, dispatch, driving, tip, wallet }

class TrialWalkthrough extends StatelessWidget {
  const TrialWalkthrough({
    super.key,
    required this.step,
    required this.onDismiss,
  });

  final TrialGuideStep step;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final text = switch (step) {
      TrialGuideStep.parcel => strings.trialGuideParcel,
      TrialGuideStep.dispatch => strings.trialGuideDispatch,
      TrialGuideStep.tip => strings.trialGuideTip,
      TrialGuideStep.wallet => strings.trialGuideWallet,
      TrialGuideStep.driving => '',
    };
    final last = step == TrialGuideStep.wallet;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 338),
      child: Semantics(
        liveRegion: true,
        child: Stack(
          alignment: AlignmentDirectional.centerEnd,
          children: [
            IgnorePointer(
              child: Raised(
                face: TrialsColors.cream,
                edge: TrialsColors.goldDeep,
                radius: 14,
                depth: 4,
                padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        text,
                        style: const TextStyle(
                          color: TrialsColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 76, height: 36),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 5),
              child: TextButton(
                key: const ValueKey('trial-guide-dismiss'),
                style: TextButton.styleFrom(
                  foregroundColor: TrialsColors.ink,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: TrialSoundScope.tap(context, onDismiss),
                child: Text(
                  last ? strings.trialResume : strings.trialGuideSkip,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TrialGuideFocus extends StatelessWidget {
  const TrialGuideFocus({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) => active
      ? DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xffffd16e), width: 3),
            borderRadius: BorderRadius.circular(12),
          ),
          child: child,
        )
      : child;
}
