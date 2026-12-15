import '../format.dart';

/// Hesaplama sırasında toplanan uyarılar.
class Warnings {
  final List<String> items = [];
  void add(String w) {
    if (!items.contains(w)) items.add(w);
  }

  bool get isEmpty => items.isEmpty;
}

/// Güvenli bölme: payda 0 ise 0 döner ve (isteğe bağlı) uyarı ekler.
double sdiv(double a, double b, [Warnings? w, String? msg]) {
  if (b == 0 || b.isNaN || b.isInfinite) {
    if (w != null && msg != null && a != 0) w.add(msg);
    return 0;
  }
  return a / b;
}

/// Haritadan sayı okur; negatifse uyarı verip 0 kabul eder.
/// [required] true ise ve değer girilmemişse "eksik bilgi" uyarısı verir.
double readNum(Map<String, dynamic> m, String key, String label, Warnings w,
    {bool required = false}) {
  final raw = m[key];
  if (!hasValue(raw)) {
    if (required) w.add('Eksik bilgi: $label girilmemiş (0 kabul edildi).');
    return 0;
  }
  final v = toD(raw);
  if (v < 0) {
    w.add('Hatalı değer: $label negatif olamaz (0 kabul edildi).');
    return 0;
  }
  if (v.isNaN || v.isInfinite) {
    w.add('Hatalı değer: $label geçersiz.');
    return 0;
  }
  if (required && v == 0) {
    w.add('Eksik bilgi: $label sıfır girilmiş.');
  }
  return v;
}

bool readBool(Map<String, dynamic> m, String key, {bool def = false}) {
  final v = m[key];
  if (v is bool) return v;
  if (v is String) return v == 'true' || v == '1';
  if (v is num) return v != 0;
  return def;
}

String readStr(Map<String, dynamic> m, String key, {String def = ''}) {
  final v = m[key];
  if (v == null) return def;
  return v.toString();
}

/// Maliyet dökümü satırı.
class CostLine {
  final String label;
  final double value; // ana değer (TL)
  final String? note;
  final double? perHour;
  final double? monthly;
  const CostLine(this.label, this.value, {this.note, this.perHour, this.monthly});
}

double roundTo(double v, int decimals) {
  final f = _pow10(decimals);
  return (v * f).roundToDouble() / f;
}

double _pow10(int n) {
  var r = 1.0;
  for (var i = 0; i < n; i++) {
    r *= 10;
  }
  return r;
}
