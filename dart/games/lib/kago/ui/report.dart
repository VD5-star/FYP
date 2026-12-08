import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

class Report {
  static bool _ready = false;
  static bool _allowed = true;

  static Future<void> start() async {
    if (kDebugMode) return;
    try {
      await Firebase.initializeApp();
      _ready = true;
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(_allowed);
    } catch (_) {
      _ready = false;
    }
  }

  static Future<void> allow(bool on) async {
    _allowed = on;
    if (!_ready) return;
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(on);
  }

  static void error(Object e, StackTrace? s, {String where = '', bool fatal = false}) {
    if (!_ready || !_allowed) return;
    FirebaseCrashlytics.instance.recordError(
      e.runtimeType.toString(),
      s,
      reason: where,
      fatal: fatal,
    );
  }
}
