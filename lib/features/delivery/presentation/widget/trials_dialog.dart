import 'package:material_ui/material_ui.dart';

import '../../../../common/resources/app_theme.dart';
import '../../../../gen/colors.gen.dart';
import 'career_motion.dart';
import 'trials_effects.dart';

abstract final class TrialsColors {
  static const ink = ColorName.careerInk;
  static const cream = Color(0xfffff4d7);
  static const gold = Color(0xfff4bd61);
  static const mint = Color(0xffd0eee2);
  static const border = Color(0xffdbcdae);
  static const inkSoft = Color(0xff4c6368);
  static const creamLight = Color(0xfffffbec);
  static const highlight = Color(0xffffffff);
  static const shadow = Color(0x66000000);
  static const slabEdge = Color(0xff8a6a3c);
  static const goldLight = Color(0xffffdf8e);
  static const goldDeep = Color(0xffc98a2e);
  static const goldShade = Color(0xff9e5c18);
  static const starGold = Color(0xfff5aa2a);
  static const mintLight = Color(0xffeafaf3);
  static const tealDeep = Color(0xff3e8a78);
  static const coral = Color(0xffef7a5a);
  static const socket = Color(0xffd9c7a2);
  static const socketDeep = Color(0xffc2ad84);
  static const coralDeep = Color(0xffb8462c);
  static const hud = Color(0xff28494e);
  static const hudBorder = Color(0xff58776e);
  static const skin = Color(0xfff2c9a0);
  static const hair = Color(0xff3a2a20);
  static const hairSalt = Color(0xff6d625a);
  static const hairGrey = Color(0xffb4b0aa);
  static const storm = Color(0xff6c7f8c);
  static const skyTop = Color(0xff9fd8e6);
  static const skyDawn = Color(0xffffd9a0);
  static const sea = Color(0xff4fa3a5);
  static const seaDeep = Color(0xff2f7f86);
  static const grass = Color(0xffa8d58a);
  static const grassDeep = Color(0xff79b46a);
  static const leaf = Color(0xff5f9e5b);
  static const leafDeep = Color(0xff3f7a46);
  static const trunk = Color(0xff8a5a36);
  static const road = Color(0xff56656c);
  static const roadEdge = Color(0xff34444b);
  static const lane = Color(0xfffff1c4);
  static const sand = Color(0xfff0d9a4);
  static const dusk = Color(0xffc9a7c9);
  static const duskDeep = Color(0xff8f78a6);
  static const brick = Color(0xffe58f6b);
}

Future<T?> showTrialsDialog<T>(
  BuildContext context,
  WidgetBuilder builder, {
  TrialsEffects? effects,
}) {
  final feedback = effects ?? TrialSoundScope.of(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: TrialsColors.ink.withValues(alpha: .73),
    transitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 280),
    pageBuilder: (context, _, _) {
      final dialog = Theme(
        data: AppTheme.deliveryTheme(Theme.of(context)),
        child: Builder(builder: builder),
      );
      return feedback == null
          ? dialog
          : TrialSoundScope(effects: feedback, child: dialog);
    },
    transitionBuilder: (context, animation, _, child) {
      final rise = CurvedAnimation(
        parent: animation,
        curve: const Cubic(.2, 1, .3, 1),
        reverseCurve: Curves.easeIn,
      );
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, .06),
            end: Offset.zero,
          ).animate(rise),
          child: ScaleTransition(
            scale: Tween(begin: .96, end: 1.0).animate(rise),
            child: child,
          ),
        ),
      );
    },
  );
}

class TrialsDialog extends StatelessWidget {
  const TrialsDialog({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.subtitle,
    this.footer,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final String? subtitle;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    constraints: const BoxConstraints(maxWidth: 480),
    backgroundColor: Colors.transparent,
    elevation: 0,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: TrialsColors.ink,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: TrialsColors.shadow,
            offset: Offset(0, 14),
            blurRadius: 24,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: TrialsColors.cream,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: TrialsColors.hudBorder, width: 2.5),
          ),
          child: _body(context),
        ),
      ),
    ),
  );

  Widget _body(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DecoratedBox(
        decoration: const BoxDecoration(
          color: TrialsColors.ink,
          border: Border(
            bottom: BorderSide(color: TrialsColors.gold, width: 3),
          ),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 7, 6, 7),
          child: Row(
            children: [
              PopIn(
                scale: 0,
                from: Offset.zero,
                index: 2,
                child: Raised(
                  face: TrialsColors.mint,
                  edge: TrialsColors.tealDeep,
                  radius: 12,
                  depth: 4,
                  shadow: false,
                  padding: const EdgeInsets.all(6),
                  child: Icon(icon, color: TrialsColors.ink, size: 21),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: TrialsColors.cream,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        shadows: [
                          Shadow(
                            color: TrialsColors.shadow,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                    if (subtitle case final line?)
                      Text(
                        line,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: TrialsColors.mint,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              ChunkyRoundButton(
                icon: Icons.close_rounded,
                tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                face: TrialsColors.coral,
                edge: TrialsColors.coralDeep,
                size: 36,
                onPressed: TrialSoundScope.tap(
                  context,
                  () => Navigator.of(context).pop(),
                )!,
              ),
            ],
          ),
        ),
      ),
      Flexible(child: child),
      ?footer,
    ],
  );
}
