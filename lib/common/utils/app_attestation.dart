import 'dart:developer';

import 'package:firebase_app_check/firebase_app_check.dart';

Future<void> configureAppAttestation() async {
  if (!const bool.fromEnvironment('FIREBASE_APP_CHECK')) return;
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: const AndroidPlayIntegrityProvider(),
      providerApple: const AppleDeviceCheckProvider(),
    );
  } on FirebaseException catch (error) {
    log(error.code, name: 'App Check initialization');
  }
}
