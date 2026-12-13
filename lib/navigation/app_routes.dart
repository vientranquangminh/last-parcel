import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/authentication/presentation/view/login_page.dart';
import '../features/delivery/presentation/view/delivery_page.dart';
import 'route_const.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

final goRouterProvider = Provider((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutePath.delivery,
    routes: [
      GoRoute(
        name: AppRouteName.delivery,
        path: AppRoutePath.delivery,
        builder: (context, state) => const DeliveryPage(),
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
