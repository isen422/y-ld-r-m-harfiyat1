import '../format.dart';
import '../models.dart';

class QuoteLine {
  final String name;
  final double qty;
  final String unit;
  final double price;
  const QuoteLine(this.name, this.qty, this.unit, this.price);
  double get total => qty * price;
}

class QuoteTotals {
  final List<QuoteLine> lines;
  final double subtotal;
  final double discount;
  final double net;
  final double vat;
  final double total;
  final double vatRate;
  final double discountRate;
  const QuoteTotals(this.lines, this.subtotal, this.discount, this.net, this.vat, this.total, this.vatRate, this.discountRate);
}

List<QuoteLine> quoteLines(Map<String, dynamic> d) {
  final raw = d['kalemler'];
  if (raw is! List) return [];
  return raw.whereType<Map>().map((m) {
    return QuoteLine((m['ad'] ?? '').toString(), toD(m['miktar']), (m['birim'] ?? '').toString(), toD(m['fiyat']));
  }).toList();
}

/// Teklif toplamları: iskonto kalem toplamından, KDV iskontolu net tutardan hesaplanır.
QuoteTotals quoteTotals(Map<String, dynamic> d) {
  final lines = quoteLines(d);
  final sub = lines.fold<double>(0, (a, l) => a + l.total);
  var dr = toD(d['iskonto']);
  if (dr < 0) dr = 0;
  if (dr > 100) dr = 100;
  final disc = sub * dr / 100;
  final net = sub - disc;
  final vr = hasValue(d['kdv']) ? toD(d['kdv']) : 20.0;
  final vat = net * vr / 100;
  return QuoteTotals(lines, sub, disc, net, vat, net + vat, vr, dr);
}

/// Teklif numarası: TKL-2026-0001
String nextQuoteNo(List<Rec> quotes, DateTime now) {
  final prefix = 'TKL-${now.year}-';
  var max = 0;
  for (final q in quotes) {
    final no = q.s('no');
    if (no.startsWith(prefix)) {
      final n = int.tryParse(no.substring(prefix.length)) ?? 0;
      if (n > max) max = n;
    }
  }
  return '$prefix${(max + 1).toString().padLeft(4, '0')}';
}
