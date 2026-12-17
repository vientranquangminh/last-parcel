import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_params.dart';
import '../../../../common/resources/app_theme.dart';
import '../../../../common/widgets/app_scaffold.dart';
import '../../../../gen/assets.gen.dart';
import '../../../../navigation/route_const.dart';
import '../../../delivery/presentation/widget/trials_dialog.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppParams.splashDuration,
  )..addStatusListener(_onStatus);
  late final Animation<double> _wordmark = _controller.drive(
    CurveTween(curve: const Interval(0, .35, curve: Curves.easeOut)),
  );
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _finish();
  }

  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    _controller.stop();
    context.go(AppRoutePath.trials);
  }

  @override
  Widget build(BuildContext context) {
    final titleStyle = AppTheme.deliveryTheme(Theme.of(context))
        .textTheme
        .headlineMedium;
    final insets = MediaQuery.viewPaddingOf(context);
    return AppPlatformScaffold(
      backgroundColor: TrialsColors.ink,
      brightness: Brightness.dark,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _finish,
        child: Padding(
          // Protect the mark from cutouts without pulling it off the centre line.
          padding: EdgeInsets.symmetric(
            horizontal: 16 + math.max(insets.left, insets.right),
            vertical: 12 + math.max(insets.top, insets.bottom),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                key: const ValueKey('splash-brand'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Assets.delivery.dispatchParcel.image(
                    key: const ValueKey('splash-mark'),
                    width: 96,
                    height: 96,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(height: 10),
                  FadeTransition(
                    opacity: _wordmark,
                    child: Text(
                      context.localization.deliveryTitle,
                      key: const ValueKey('splash-title'),
                      textAlign: TextAlign.center,
                      style: titleStyle?.copyWith(
                        color: TrialsColors.creamLight,
                        fontSize: 34,
                        height: 1.08,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
