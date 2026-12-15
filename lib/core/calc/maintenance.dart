import '../format.dart';
import 'calc_util.dart';

/// Bakım kalemi periyot birimi
enum PeriodUnit { hour, km, month }

PeriodUnit periodUnitFrom(String? s) {
  switch (s) {
    case 'km':
      return PeriodUnit.km;
    case 'ay':
      return PeriodUnit.month;
    default:
      return PeriodUnit.hour;
  }
}

String periodUnitKey(PeriodUnit u) =>
    u == PeriodUnit.km ? 'km' : (u == PeriodUnit.month ? 'ay' : 'saat');

String periodUnitLabel(PeriodUnit u) =>
    u == PeriodUnit.km ? 'km' : (u == PeriodUnit.month ? 'ay' : 'saat');

/// Bakım kalemi: bedel × adet, her "periyot" birimde bir değişir.
class MaintItem {
  String name;
  double cost; // birim bedel (TL)
  double qty; // adet
  double period; // değişim periyodu
  PeriodUnit unit;

  MaintItem({required this.name, this.cost = 0, this.qty = 1, this.period = 0, this.unit = PeriodUnit.hour});

  double get total => cost * (qty <= 0 ? 1 : qty);

  /// Birim başına maliyet (saat/km/ay başına)
  double get perUnit => period > 0 ? total / period : 0;

  Map<String, dynamic> toMap() => {
        'ad': name,
        'tutar': cost,
        'adet': qty,
        'periyot': period,
        'birim': periodUnitKey(unit),
      };

  factory MaintItem.fromMap(Map<String, dynamic> m) => MaintItem(
        name: (m['ad'] ?? '').toString(),
        cost: toD(m['tutar']),
        qty: hasValue(m['adet']) ? toD(m['adet']) : 1,
        period: toD(m['periyot']),
        unit: periodUnitFrom(m['birim']?.toString()),
      );
}

List<MaintItem> readMaintItems(Map<String, dynamic> m) {
  final raw = m['bakim_kalemleri'];
  if (raw is! List) return [];
  return raw
      .whereType<Map>()
      .map((e) => MaintItem.fromMap(Map<String, dynamic>.from(e)))
      .toList();
}

/// Bakım kalemlerini birimlere göre toplar ve hataları uyarı olarak ekler.
class MaintSums {
  double perHour = 0;
  double perKm = 0;
  double perMonth = 0;
  final List<CostLine> lines = [];
}

MaintSums sumMaint(List<MaintItem> items, Warnings w, {bool allowKm = true}) {
  final s = MaintSums();
  for (final it in items) {
    if (it.cost < 0 || it.period < 0) {
      w.add('Hatalı değer: "${it.name}" bakım kaleminde negatif değer var.');
      continue;
    }
    if (it.cost == 0) {
      w.add('Eksik bilgi: "${it.name}" bakım bedeli girilmemiş.');
      continue;
    }
    if (it.period == 0) {
      w.add('Eksik bilgi: "${it.name}" değişim periyodu girilmemiş, maliyete eklenemedi.');
      continue;
    }
    switch (it.unit) {
      case PeriodUnit.hour:
        s.perHour += it.perUnit;
        break;
      case PeriodUnit.km:
        if (!allowKm) {
          w.add('"${it.name}" km periyotlu ama bu makinede km takibi yok; saat bazına çevirin.');
          continue;
        }
        s.perKm += it.perUnit;
        break;
      case PeriodUnit.month:
        s.perMonth += it.perUnit;
        break;
    }
    s.lines.add(CostLine(
        '${it.name} (${fmtNum(it.total)} TL / ${fmtNum(it.period, decimals: 0)} ${periodUnitLabel(it.unit)})',
        it.perUnit,
        note: '${periodUnitLabel(it.unit)} başına'));
  }
  return s;
}

/// İş makinesi için varsayılan bakım kalemleri
List<Map<String, dynamic>> defaultMachineMaint({double oilPeriod = 250}) => [
      {'ad': 'Motor yağı', 'tutar': '', 'adet': 1, 'periyot': oilPeriod, 'birim': 'saat'},
      {'ad': 'Yağ filtresi', 'tutar': '', 'adet': 1, 'periyot': oilPeriod, 'birim': 'saat'},
      {'ad': 'Mazot filtresi', 'tutar': '', 'adet': 1, 'periyot': 500, 'birim': 'saat'},
      {'ad': 'Hava filtresi', 'tutar': '', 'adet': 1, 'periyot': 500, 'birim': 'saat'},
      {'ad': 'Hidrolik yağ', 'tutar': '', 'adet': 1, 'periyot': 2000, 'birim': 'saat'},
      {'ad': 'Şanzıman yağı', 'tutar': '', 'adet': 1, 'periyot': 1000, 'birim': 'saat'},
      {'ad': 'Gres', 'tutar': '', 'adet': 1, 'periyot': 100, 'birim': 'saat'},
      {'ad': 'Lastik', 'tutar': '', 'adet': 4, 'periyot': 4000, 'birim': 'saat'},
      {'ad': 'Akü', 'tutar': '', 'adet': 1, 'periyot': 36, 'birim': 'ay'},
    ];

/// Kamyon için varsayılan bakım kalemleri (lastikler ayrı alanda)
List<Map<String, dynamic>> defaultTruckMaint() => [
      {'ad': 'Motor yağı + filtre', 'tutar': '', 'adet': 1, 'periyot': 15000, 'birim': 'km'},
      {'ad': 'Mazot filtresi', 'tutar': '', 'adet': 1, 'periyot': 30000, 'birim': 'km'},
      {'ad': 'Hava filtresi', 'tutar': '', 'adet': 1, 'periyot': 30000, 'birim': 'km'},
      {'ad': 'Şanzıman yağı', 'tutar': '', 'adet': 1, 'periyot': 100000, 'birim': 'km'},
      {'ad': 'Diferansiyel yağı', 'tutar': '', 'adet': 1, 'periyot': 100000, 'birim': 'km'},
      {'ad': 'Akü', 'tutar': '', 'adet': 2, 'periyot': 36, 'birim': 'ay'},
    ];
