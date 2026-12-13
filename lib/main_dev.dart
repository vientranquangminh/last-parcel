import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'common/resources/app_config.dart';
import 'common/utils/riverpod_logger.dart';
import 'common/utils/game_diagnostics.dart';
import 'firebase_options_dev.dart';
import 'flavor_config.dart';
import 'my_app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final emulatorHost = const String.fromEnvironment('FIREBASE_EMULATOR_HOST')
      .trim();
  if (kDebugMode && emulatorHost.isNotEmpty) {
    await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8180);
  }
  await GameDiagnostics.configure();
  FlavorConfig(appFlavor: Flavor.development);
  await AppConfiguration.ensureAppConfiguration();
  runApp(ProviderScope(observers: [RiverpodLogger()], child: const MyApp()));
}
