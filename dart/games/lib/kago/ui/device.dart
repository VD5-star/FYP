import 'package:flutter/services.dart';

class Device {
  static const MethodChannel _ch = MethodChannel('psybot/device');

  static Future<T?> _call<T>(String m, [Object? args]) async {
    try {
      return await _ch.invokeMethod<T>(m, args);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> files() => _call<String>('files');

  static Future<bool> dial(String number) async =>
      await _call<bool>('dial', <String, String>{'number': number}) ?? false;

  static Future<bool> open(String url) async =>
      await _call<bool>('open', <String, String>{'url': url}) ?? false;

  static Future<bool> canText() async => await _call<bool>('canText') ?? false;

  static Future<bool> askText() async => await _call<bool>('askText') ?? false;

  static Future<bool> text(String number, String body) async =>
      await _call<bool>('text', <String, String>{
        'number': number,
        'body': body,
      }) ??
      false;

  static Future<String?> pickAudio() => _call<String>('pickAudio');
}
