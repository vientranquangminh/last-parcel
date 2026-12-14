import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/authentication/presentation/view/login_page.dart';
import '../features/delivery/presentation/view/delivery_page.dart';
import '../features/delivery/presentation/view/delivery_trials_page.dart';
import '../features/delivery/presentation/view/cosmetic_shop_page.dart';
import '../features/delivery/presentation/view/daily_challenge_page.dart';
import '../features/delivery/presentation/view/rush_page.dart';
import '../features/splash/presentation/view/splash_page.dart';
import '../flavor_config.dart';
import 'route_const.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

final goRouterProvider = Provider((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutePath.splash,
    routes: [
      GoRoute(
        name: AppRouteName.splash,
        path: AppRoutePath.splash,
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        name: AppRouteName.delivery,
        path: AppRoutePath.delivery,
        builder: (context, state) => const DeliveryPage(),
      ),
      GoRoute(
        name: AppRouteName.cosmeticShop,
        path: AppRoutePath.cosmeticShop,
        builder: (context, state) => const CosmeticShopPage(),
      ),
      GoRoute(
        name: AppRouteName.dailyChallenge,
        path: AppRoutePath.dailyChallenge,
        builder: (context, state) => const DailyChallengePage(),
      ),
      GoRoute(
        name: AppRouteName.rush,
        path: AppRoutePath.rush,
        builder: (context, state) => const RushPage(),
      ),
      GoRoute(
        name: AppRouteName.trials,
        path: AppRoutePath.trials,
        redirect: (context, state) =>
            FlavorConfig.isProduction ? AppRoutePath.delivery : null,
        builder: (context, state) => const DeliveryTrialsPage(),
      ),
      GoRoute(
        name: AppRouteName.onboarding,
        path: AppRoutePath.onboarding,
        pageBuilder: (context, state) =>
            CupertinoPage(child: const LoginPage()),
      ),
    ],
  );
});
