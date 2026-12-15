import 'dart:convert';

import '../core/models.dart';

const String backupAppName = 'YILDIRIM HAFRİYAT PRO';
const int backupFormatVersion = 1;

class DecodedBackup {
  final List<Rec> records;
  final Map<String, String> settings;
  final DateTime? createdAt;
  const DecodedBackup(this.records, this.settings, this.createdAt);
}

/// Tüm kayıtları ve ayarları JSON yedek metnine dönüştürür.
String encodeBackup(List<Rec> records, Map<String, String> settings) {
  final map = {
    'uygulama': backupAppName,
    'surum': backupFormatVersion,
    'tarih': DateTime.now().toIso8601String(),
    'kayit_sayisi': records.length,
    'ayarlar': settings,
    'kayitlar': records.map((r) => r.toJson()).toList(),
  };
  return const JsonEncoder.withIndent(' ').convert(map);
}

/// JSON yedek metnini çözer. Geçersizse FormatException fırlatır.
DecodedBackup decodeBackup(String text) {
  dynamic j;
  try {
    j = jsonDecode(text);
  } catch (_) {
    throw const FormatException('Dosya geçerli bir JSON değil.');
  }
  if (j is! Map || j['uygulama'] != backupAppName || j['kayitlar'] is! List) {
    throw const FormatException('Bu dosya bir Yıldırım Hafriyat PRO yedeği değil.');
  }
  final recs = <Rec>[];
  for (final e in (j['kayitlar'] as List)) {
    if (e is Map) recs.add(Rec.fromJson(Map<String, dynamic>.from(e)));
  }
  final settings = <String, String>{};
  final s = j['ayarlar'];
  if (s is Map) {
    s.forEach((k, v) => settings[k.toString()] = v?.toString() ?? '');
  }
  return DecodedBackup(recs, settings, DateTime.tryParse(j['tarih']?.toString() ?? ''));
}
