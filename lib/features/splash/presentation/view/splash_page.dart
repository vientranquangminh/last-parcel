import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_params.dart';
import '../../../../common/resources/app_theme.dart';
import '../../../../common/widgets/app_scaffold.dart';
import '../../../../flavor_config.dart';
import '../../../../navigation/route_const.dart';
import '../widget/parcel_delivery_scene.dart';

/// Animated splash that hands over to the delivery page.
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
  late final Animation<double> _title = CurvedAnimation(
    parent: _controller,
    curve: const Interval(.55, .85, curve: Curves.easeOutBack),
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

  /// Opens the game once the animation ends.
  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _finish();
  }

  /// Leaves the splash for the delivery page once.
  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    context.go(
      FlavorConfig.isStaging ? AppRoutePath.trials : AppRoutePath.delivery,
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.deliveryTheme(Theme.of(context)),
    child: Builder(
      builder: (context) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final strings = context.localization;
        return AppPlatformScaffold(
          backgroundColor: colors.surfaceContainer,
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _finish,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 340.w,
                    height: 220.h,
                    child: ParcelDeliveryScene(progress: _controller),
                  ),
                  SizedBox(height: 20.h),
                  AnimatedBuilder(
                    animation: _title,
                    builder: (context, child) => Opacity(
                      opacity: _title.value.clamp(0, 1),
                      child: Transform.translate(
                        offset: Offset(0, (1 - _title.value) * 24.h),
                        child: child,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          strings.deliveryTitle,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          strings.splashTagline,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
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
