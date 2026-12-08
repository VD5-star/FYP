import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../core/seal.dart';

class Vault {
  static const FlutterSecureStorage _box = FlutterSecureStorage();
  static final LocalAuthentication _auth = LocalAuthentication();

  static Future<Seal?> seal() async {
    try {
      String? key = await _box.read(key: 'store-key');
      if (key == null) {
        key = Seal.newKey();
        await _box.write(key: 'store-key', value: key);
      }
      return Seal(key);
    } catch (_) {
      return null;
    }
  }

  static Future<void> setPin(String pin) async {
    try {
      await _box.write(key: 'pin', value: pin);
    } catch (_) {}
  }

  static Future<bool> checkPin(String pin) async {
    try {
      return await _box.read(key: 'pin') == pin;
    } catch (_) {
      return false;
    }
  }

  static Future<void> clearPin() async {
    try {
      await _box.delete(key: 'pin');
    } catch (_) {}
  }

  static Future<bool> canFingerprint() async {
    try {
      return await _auth.isDeviceSupported() &&
          (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> fingerprint() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Unlock PsyBot',
        biometricOnly: true,
      );
    } catch (_) {
      return false;
    }
  }
}
