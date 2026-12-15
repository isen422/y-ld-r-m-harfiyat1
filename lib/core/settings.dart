import 'package:flutter/material.dart';

import 'calc/pricing.dart';
import 'db.dart';
import 'format.dart';
import 'models.dart';

/// Uygulama ayarlarına tip güvenli erişim.
class S {
  static String str(String k, [String def = '']) => Db.I.setting(k, def);
  static double n(String k, [double def = 0]) {
    final v = Db.I.setting(k);
    if (v.isEmpty) return def;
    return parseNum(v) ?? def;
  }

  static bool flag(String k, [bool def = false]) {
    final v = Db.I.setting(k);
    if (v.isEmpty) return def;
    return v == 'true';
  }

  static Future<void> put(String k, String v) => Db.I.setSetting(k, v);

  static double get fuelPrice => n('mazot_fiyati', 0);
  static double get vatRate => n('kdv_orani', 20);
  static double get profitRate => n('kar_orani', 20);
  static ProfitMode get profitMode => profitModeFrom(str('kar_modu', 'markup'));
  static double? get incomeTaxRate {
    final v = n('vergi_orani', 0);
    return v > 0 ? v : null;
  }

  static String get companyName => str('firma_adi', 'Yıldırım Hafriyat');

  /// Mazot fiyatını değiştirir ve fiyat geçmişine kaydeder.
  /// Kayıtlı maliyet hesapları (anlık görüntüler) DEĞİŞMEZ.
  static Future<void> setFuelPrice(double price) async {
    final old = fuelPrice;
    await put('mazot_fiyati', price.toString());
    if (old != price) {
      await Db.I.save(Rec(type: T.mazotFiyat, data: {
        'tarih': DateTime.now().toIso8601String(),
        'fiyat': price,
        'eski_fiyat': old,
      }));
    }
  }

  static ThemeMode get themeMode {
    switch (str('tema', 'sistem')) {
      case 'acik':
        return ThemeMode.light;
      case 'koyu':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}
