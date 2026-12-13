import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GameDiagnostics {
  static const available = bool.fromEnvironment('GAME_DIAGNOSTICS');
  static const _key = 'share_game_diagnostics';
  static final optedIn = ValueNotifier(false);

  static Future<void> configure() async {
    final enabled =
        available && await SharedPreferencesAsync().getBool(_key) == true;
    await _apply(enabled);
    if (!available) return;
    final previousFlutterError = FlutterError.onError;
    FlutterError.onError = (details) {
      previousFlutterError?.call(details);
      if (optedIn.value) {
        unawaited(
          _ignoreFailure(
            () => FirebaseCrashlytics.instance.recordFlutterFatalError(details),
          ),
        );
      }
    };
    final previousPlatformError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      final handled = previousPlatformError?.call(error, stack) ?? false;
      if (optedIn.value) {
        unawaited(
          _ignoreFailure(
            () => FirebaseCrashlytics.instance.recordError(
              error,
              stack,
              fatal: true,
            ),
          ),
        );
      }
      return handled;
    };
  }

  static Future<void> setOptIn(bool enabled) async {
    if (!available) return;
    await SharedPreferencesAsync().setBool(_key, enabled);
    await _apply(enabled);
  }

  static Future<void> _apply(bool enabled) async {
    optedIn.value = enabled;
    await _ignoreFailure(
      () => FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(enabled),
    );
    await _ignoreFailure(
      () =>
          FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(enabled),
    );
  }

  static void event(String name, Map<String, Object> parameters) {
    if (!optedIn.value) return;
    unawaited(
      _ignoreFailure(
        () => FirebaseAnalytics.instance.logEvent(
          name: name,
          parameters: parameters,
        ),
      ),
    );
  }

  static Future<void> _ignoreFailure(Future<void> Function() action) async {
    try {
      await action();
    } on Exception {
      return;
    }
  }
}
