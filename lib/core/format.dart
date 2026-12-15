/// Türkçe sayı ve para biçimlendirme yardımcıları.
/// Örnek: 1250000.5 -> "1.250.000,50 TL"
library;

String _groupInt(String digits) {
  final buf = StringBuffer();
  final len = digits.length;
  for (var i = 0; i < len; i++) {
    buf.write(digits[i]);
    final rest = len - i - 1;
    if (rest > 0 && rest % 3 == 0) buf.write('.');
  }
  return buf.toString();
}

/// Sayıyı Türkçe biçimde yazar. [decimals] ondalık basamak sayısı.
String fmtNum(double? value, {int decimals = 2}) {
  if (value == null || value.isNaN) return '-';
  if (value.isInfinite) return '∞';
  final neg = value < 0;
  final fixed = value.abs().toStringAsFixed(decimals);
  final parts = fixed.split('.');
  var s = _groupInt(parts[0]);
  if (decimals > 0) s = '$s,${parts[1]}';
  if (neg && fixed.replaceAll(RegExp(r'[0.]'), '').isNotEmpty) s = '-$s';
  return s;
}

/// Para biçimi: 1.250.000,50 TL
String fmtTL(double? value, {int decimals = 2}) {
  if (value == null || value.isNaN) return '-';
  return '${fmtNum(value, decimals: decimals)} TL';
}

/// Yüzde biçimi: %12,50
String fmtPct(double? value, {int decimals = 2}) {
  if (value == null || value.isNaN || value.isInfinite) return '-';
  return '%${fmtNum(value, decimals: decimals)}';
}

/// Kullanıcı girişini sayıya çevirir. Hem "1.250.000,50" hem "1250000.50"
/// biçimlerini kabul eder. Geçersizse null döner.
double? parseNum(String? input) {
  if (input == null) return null;
  var s = input.trim().replaceAll(' ', '').replaceAll('TL', '').replaceAll('%', '');
  if (s.isEmpty) return null;
  final hasComma = s.contains(',');
  final dotCount = '.'.allMatches(s).length;
  if (hasComma) {
    // Türkçe biçim: noktalar binlik, virgül ondalık
    s = s.replaceAll('.', '').replaceAll(',', '.');
  } else if (dotCount > 1) {
    s = s.replaceAll('.', '');
  } else if (dotCount == 1) {
    final idx = s.indexOf('.');
    final after = s.length - idx - 1;
    // "2.500" -> 2500 (binlik ayırıcı kabul edilir)
    if (after == 3 && idx > 0) s = s.replaceAll('.', '');
  }
  return double.tryParse(s);
}

/// Bir alan değerini (String/num/null) double'a çevirir.
double toD(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  if (v is String) return parseNum(v) ?? 0;
  return 0;
}

/// Alan değeri girilmiş mi? (boş / null değilse true)
bool hasValue(dynamic v) {
  if (v == null) return false;
  if (v is String) return v.trim().isNotEmpty;
  return true;
}

String two(int n) => n.toString().padLeft(2, '0');

/// gg.aa.yyyy
String fmtDate(DateTime? d) {
  if (d == null) return '-';
  return '${two(d.day)}.${two(d.month)}.${d.year}';
}

String fmtDateTime(DateTime? d) {
  if (d == null) return '-';
  return '${fmtDate(d)} ${two(d.hour)}:${two(d.minute)}';
}

/// ISO veya gg.aa.yyyy biçimindeki tarihi çözer.
DateTime? parseDate(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  final iso = DateTime.tryParse(s);
  if (iso != null) return iso;
  final m = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$').firstMatch(s);
  if (m != null) {
    return DateTime(int.parse(m.group(3)!), int.parse(m.group(2)!), int.parse(m.group(1)!));
  }
  return null;
}

String isoDate(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

const List<String> trMonths = [
  'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
  'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'
];

/// Saat (ondalık) -> "12 sa 30 dk"
String fmtHours(double h) {
  if (h.isNaN || h.isInfinite) return '-';
  final totalMin = (h * 60).round();
  final hh = totalMin ~/ 60;
  final mm = totalMin % 60;
  if (hh == 0) return '$mm dk';
  return '$hh sa ${two(mm)} dk';
}
