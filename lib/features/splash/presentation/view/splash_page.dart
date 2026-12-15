import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_params.dart';
import '../../../../common/resources/app_theme.dart';
import '../../../../common/widgets/app_scaffold.dart';
import '../../../../navigation/route_const.dart';
import '../widget/parcel_delivery_scene.dart';

/// Animated splash that opens the Trials campaign.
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

  /// Leaves the splash for the campaign once.
  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    context.go(AppRoutePath.trials);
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
            child: SafeArea(
              minimum: const EdgeInsets.all(20),
              child: LayoutBuilder(
                builder: (context, size) {
                  final landscape = size.maxWidth >= size.maxHeight;
                  final width = math.min(
                    480.0,
                    math.min(
                      size.maxWidth * (landscape ? .56 : 1),
                      size.maxHeight * (landscape ? 1.5 : .8),
                    ),
                  );
                  final scene = SizedBox(
                    key: const ValueKey('splash-scene'),
                    width: width,
                    height: width / 1.6,
                    child: ClipRect(
                      child: ParcelDeliveryScene(progress: _controller),
                    ),
                  );
                  final title = AnimatedBuilder(
                    key: const ValueKey('splash-title'),
                    animation: _title,
                    builder: (context, child) => Opacity(
                      opacity: _title.value.clamp(0, 1),
                      child: Transform.translate(
                        offset: Offset(0, (1 - _title.value) * 18),
                        child: child,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: landscape
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Text(
                          strings.deliveryTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          strings.splashTagline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: landscape
                          ? Row(
                              children: [
                                Expanded(child: title),
                                const SizedBox(width: 16),
                                scene,
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                scene,
                                const SizedBox(height: 16),
                                title,
                              ],
                            ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    ),
  );
}
