import 'dart:math' as math;

/// Basit ifade değerlendirici: + − × ÷ ( ) % ve ondalık (virgül veya nokta).
/// Hatalı ifadede FormatException fırlatır.
class ExprEval {
  final String src;
  int _pos = 0;
  ExprEval(String input)
      : src = input
            .replaceAll('×', '*')
            .replaceAll('÷', '/')
            .replaceAll('−', '-')
            .replaceAll(',', '.')
            .replaceAll(' ', '');

  static double eval(String input) {
    final e = ExprEval(input);
    if (e.src.isEmpty) return 0;
    final v = e._expr();
    if (e._pos < e.src.length) {
      throw FormatException('Beklenmeyen karakter: ${e.src[e._pos]}');
    }
    if (v.isNaN || v.isInfinite) throw const FormatException('Sıfıra bölme');
    return v;
  }

  String? get _peek => _pos < src.length ? src[_pos] : null;

  double _expr() {
    var v = _term();
    while (_peek == '+' || _peek == '-') {
      final op = src[_pos++];
      final r = _term();
      v = op == '+' ? v + r : v - r;
    }
    return v;
  }

  double _term() {
    var v = _factor();
    while (_peek == '*' || _peek == '/') {
      final op = src[_pos++];
      final r = _factor();
      if (op == '/') {
        if (r == 0) throw const FormatException('Sıfıra bölme');
        v = v / r;
      } else {
        v = v * r;
      }
    }
    return v;
  }

  double _factor() {
    if (_peek == '-') {
      _pos++;
      return -_factor();
    }
    if (_peek == '+') {
      _pos++;
      return _factor();
    }
    double v;
    if (_peek == '(') {
      _pos++;
      v = _expr();
      if (_peek != ')') throw const FormatException('Parantez kapanmamış');
      _pos++;
    } else {
      final start = _pos;
      while (_peek != null && RegExp(r'[0-9.]').hasMatch(_peek!)) {
        _pos++;
      }
      if (start == _pos) throw const FormatException('Sayı bekleniyor');
      final parsed = double.tryParse(src.substring(start, _pos));
      if (parsed == null) throw const FormatException('Hatalı sayı');
      v = parsed;
    }
    if (_peek == '%') {
      _pos++;
      v = v / 100;
    }
    return v;
  }
}

// ---- Pratik hesaplar ----

double percentOf(double value, double pct) => value * pct / 100;

/// a, b'nin yüzde kaçı?
double whatPercent(double a, double b) => b == 0 ? 0 : a / b * 100;

/// Yüzde değişim
double percentChange(double from, double to) => from == 0 ? 0 : (to - from) / from * 100;

double discounted(double price, double pct) => price * (1 - pct / 100);

double area(double length, double width) => length * width;

double volume(double length, double width, double depth) => length * width * depth;

/// Temel kazı hacmi: (taban + şev payı) — basit prizmatik kazı, kabarma katsayısı ile
/// gevşek hacim de döner. Şev: her iki yanda derinlik × şev oranı kadar genişleme.
class ExcavationVolume {
  final double bankM3; // yerinde (sıkı) hacim
  final double looseM3; // kabarmış hacim
  const ExcavationVolume(this.bankM3, this.looseM3);
}

ExcavationVolume excavationVolume({
  required double length,
  required double width,
  required double depth,
  double slopeRatio = 0, // yatay/dikey (ör. 0,5)
  double swellPct = 0, // kabarma %
}) {
  // Kesik piramit (prizmoidal) formül
  final topL = length + 2 * depth * slopeRatio;
  final topW = width + 2 * depth * slopeRatio;
  final a1 = length * width;
  final a2 = topL * topW;
  final v = depth / 3 * (a1 + a2 + math.sqrt(a1 * a2));
  return ExcavationVolume(v, v * (1 + swellPct / 100));
}

/// Dolgu hacmi: sıkışma payına göre gereken gevşek malzeme
double fillLooseVolume(double compactedM3, double shrinkPct) {
  if (shrinkPct >= 100) return 0;
  return compactedM3 / (1 - shrinkPct / 100);
}

double tonsFromM3(double m3, double density) => m3 * density;
double m3FromTons(double tons, double density) => density == 0 ? 0 : tons / density;

/// Kamyon kapasitesine göre gereken sefer sayısı (yukarı yuvarlanır)
int tripsNeeded(double quantity, double capacity) {
  if (capacity <= 0 || quantity <= 0) return 0;
  return (quantity / capacity - 1e-9).ceil();
}

double hoursToMinutes(double h) => h * 60;
double minutesToHours(double m) => m / 60;
