import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'common/resources/app_config.dart';
import 'common/utils/riverpod_logger.dart';
import 'common/utils/game_diagnostics.dart';
import 'common/utils/app_attestation.dart';
import 'firebase_options_production.dart';
import 'flavor_config.dart';
import 'my_app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await configureAppAttestation();
  await GameDiagnostics.configure();
  FlavorConfig(appFlavor: Flavor.production);
  await AppConfiguration.ensureAppConfiguration();
  runApp(ProviderScope(observers: [RiverpodLogger()], child: const MyApp()));
}
