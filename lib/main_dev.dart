import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'common/resources/app_config.dart';
import 'common/utils/riverpod_logger.dart';
import 'flavor_config.dart';
import 'my_app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlavorConfig(appFlavor: Flavor.development);
  await AppConfiguration.ensureAppConfiguration();
  runApp(ProviderScope(observers: [RiverpodLogger()], child: const MyApp()));
}
