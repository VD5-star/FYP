import 'package:encrypt/encrypt.dart';

const String sealMark = 'k1:';

class Seal {
  Seal(String key) : _e = Encrypter(AES(Key.fromBase64(key), mode: AESMode.gcm));

  final Encrypter _e;

  static String newKey() => Key.fromSecureRandom(32).base64;

  String close(String plain) {
    final IV iv = IV.fromSecureRandom(12);
    return '$sealMark${iv.base64}:${_e.encrypt(plain, iv: iv).base64}';
  }

  String open(String text) {
    if (!text.startsWith(sealMark)) return text;
    final List<String> parts = text.substring(sealMark.length).split(':');
    return _e.decrypt64(parts[1], iv: IV.fromBase64(parts[0]));
  }
}
