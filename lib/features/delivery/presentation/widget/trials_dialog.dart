import 'package:material_ui/material_ui.dart';

import '../../../../common/resources/app_theme.dart';

abstract final class TrialsColors {
  static const ink = Color(0xff1e383f);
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
}

Future<T?> showTrialsDialog<T>(BuildContext context, WidgetBuilder builder) =>
    showDialog<T>(
      context: context,
      builder: (context) => Theme(
        data: AppTheme.deliveryTheme(Theme.of(context)),
        child: Builder(builder: builder),
      ),
      barrierColor: TrialsColors.ink.withValues(alpha: .73),
      animationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
    );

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
    backgroundColor: TrialsColors.cream,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: const BorderSide(color: Color(0xff547569), width: 2),
    ),
    child: Column(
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
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: TrialsColors.mint,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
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
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: TrialsColors.cream,
                  ),
                ),
              ],
            ),
          ),
        ),
        Flexible(child: child),
        ?footer,
      ],
    ),
  );
}
