import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';

import '../core/settings.dart';

/// PIN ve biyometrik kilit
class Auth {
  static final LocalAuthentication _la = LocalAuthentication();

  static String _hash(String pin) => sha256.convert(utf8.encode('yildirim-hafriyat:$pin')).toString();

  static bool get hasPin => S.str('pin_hash').isNotEmpty;
  static bool get biometricEnabled => S.flag('biyometrik');

  static Future<void> setPin(String? pin) async {
    if (pin == null || pin.isEmpty) {
      await S.put('pin_hash', '');
      await S.put('biyometrik', 'false');
    } else {
      await S.put('pin_hash', _hash(pin));
    }
  }

  static bool checkPin(String pin) => _hash(pin) == S.str('pin_hash');

  static Future<bool> canBiometric() async {
    try {
      return await _la.canCheckBiometrics || await _la.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> biometric() async {
    try {
      return await _la.authenticate(
        localizedReason: 'Yıldırım Hafriyat PRO kilidini açın',
        options: const AuthenticationOptions(stickyAuth: true),
      );
    } catch (_) {
      return false;
    }
  }
}
