import 'dart:ui';

import 'package:flutter/material.dart';

import 'kago/ui/app.dart';
import 'kago/ui/report.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Report.start();
  FlutterError.onError = (FlutterErrorDetails d) {
    Report.error(d.exception, d.stack, where: d.library ?? 'flutter');
    FlutterError.presentError(d);
  };
  PlatformDispatcher.instance.onError = (Object e, StackTrace s) {
    Report.error(e, s, where: 'uncaught', fatal: true);
    return true;
  };
  runApp(const KagoApp());
}
