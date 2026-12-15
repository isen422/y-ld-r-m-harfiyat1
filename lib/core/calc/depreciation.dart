import 'calc_util.dart';

/// Amortisman yöntemleri
enum DepMethod { hourly, km, yearly, fixedRate, none }

DepMethod depMethodFrom(String? s) {
  switch (s) {
    case 'km':
      return DepMethod.km;
    case 'yil':
      return DepMethod.yearly;
    case 'sabit':
      return DepMethod.fixedRate;
    case 'yok':
      return DepMethod.none;
    default:
      return DepMethod.hourly;
  }
}

String depMethodKey(DepMethod m) {
  switch (m) {
    case DepMethod.km:
      return 'km';
    case DepMethod.yearly:
      return 'yil';
    case DepMethod.fixedRate:
      return 'sabit';
    case DepMethod.none:
      return 'yok';
    case DepMethod.hourly:
      return 'saat';
  }
}

const Map<String, String> depMethodLabels = {
  'saat': 'Saat bazlı amortisman',
  'km': 'Kilometre bazlı amortisman',
  'yil': 'Yıllık (doğrusal) amortisman',
  'sabit': 'Sabit oranlı değer kaybı',
  'yok': 'Amortisman hesaplanmasın',
};

class DepInput {
  final DepMethod method;
  final bool useMarketValue; // true: güncel piyasa değeri + kalan ömür (ileriye dönük)
  final double purchasePrice;
  final double marketValue;
  final double salvageValue;
  final double lifeHours; // toplam ekonomik ömür (saat)
  final double usedHours; // güncel çalışma saati
  final double lifeKm;
  final double usedKm;
  final double lifeYears;
  final double ageYears;
  final double fixedRatePct; // yıllık değer kaybı oranı
  final double monthlyHours;
  final double monthlyKm;

  const DepInput({
    required this.method,
    this.useMarketValue = true,
    this.purchasePrice = 0,
    this.marketValue = 0,
    this.salvageValue = 0,
    this.lifeHours = 0,
    this.usedHours = 0,
    this.lifeKm = 0,
    this.usedKm = 0,
    this.lifeYears = 0,
    this.ageYears = 0,
    this.fixedRatePct = 0,
    this.monthlyHours = 0,
    this.monthlyKm = 0,
  });
}

class DepResult {
  final double baseValue; // amortismana esas değer (satış değeri düşülmeden)
  final double depreciableAmount; // kalan amortismana tabi değer
  final double perHour; // değişken (saat bazlı yöntemde)
  final double perKm; // değişken (km bazlı yöntemde)
  final double perMonthFixed; // sabit (yıllık / sabit oranlı yöntemde)
  final double perYear; // bilgi amaçlı yıllık tutar
  final double pastDepreciation; // satın alma - güncel piyasa değeri
  final double remainingLife; // kalan ömür (yönteme göre birim)
  final String remainingUnit;
  final List<List<double>> schedule; // [yıl, yıl başı değer, değer kaybı, yıl sonu değer]
  final List<String> warnings;

  const DepResult({
    required this.baseValue,
    required this.depreciableAmount,
    required this.perHour,
    required this.perKm,
    required this.perMonthFixed,
    required this.perYear,
    required this.pastDepreciation,
    required this.remainingLife,
    required this.remainingUnit,
    required this.schedule,
    required this.warnings,
  });

  /// Aylık eşdeğer amortisman (verilen aylık saat/km ile)
  double monthlyEquivalent(double monthlyHours, double monthlyKm) =>
      perMonthFixed + perHour * monthlyHours + perKm * monthlyKm;
}

/// Amortisman hesabı.
/// Kredi anapara ödemeleri ve faiz burada YOKTUR (ayrı kalemdir, mükerrer sayılmaz).
DepResult calcDepreciation(DepInput i) {
  final w = Warnings();
  var base = i.useMarketValue ? i.marketValue : i.purchasePrice;
  if (base <= 0) {
    final alt = i.useMarketValue ? i.purchasePrice : i.marketValue;
    if (alt > 0) {
      w.add(i.useMarketValue
          ? 'Güncel piyasa değeri girilmemiş; satın alma bedeli kullanıldı.'
          : 'Satın alma bedeli girilmemiş; güncel piyasa değeri kullanıldı.');
      base = alt;
    } else if (i.method != DepMethod.none) {
      w.add('Eksik bilgi: Makine değeri girilmemiş, amortisman hesaplanamadı.');
    }
  }
  final usingMarket = i.useMarketValue && i.marketValue > 0;
  final salvage = i.salvageValue;
  if (salvage > base && base > 0) {
    w.add('Tahmini satış değeri amortismana esas değerden büyük; amortisman 0 alındı.');
  }
  final depreciable = (base - salvage) > 0 ? base - salvage : 0.0;
  final past = (i.purchasePrice > 0 && i.marketValue > 0) ? i.purchasePrice - i.marketValue : 0.0;

  double perHour = 0, perKm = 0, perMonth = 0, perYear = 0, remaining = 0;
  String unit = '';
  final schedule = <List<double>>[];

  switch (i.method) {
    case DepMethod.hourly:
      unit = 'saat';
      remaining = usingMarket ? i.lifeHours - i.usedHours : i.lifeHours;
      if (i.lifeHours <= 0) {
        w.add('Eksik bilgi: Ekonomik ömür (saat) girilmemiş.');
      } else if (remaining <= 0) {
        w.add('Makine ekonomik ömrünü doldurmuş (kalan saat ≤ 0). Ekonomik ömrü güncelleyin.');
      } else {
        perHour = depreciable / remaining;
        perYear = perHour * i.monthlyHours * 12;
      }
      break;
    case DepMethod.km:
      unit = 'km';
      remaining = usingMarket ? i.lifeKm - i.usedKm : i.lifeKm;
      if (i.lifeKm <= 0) {
        w.add('Eksik bilgi: Ekonomik ömür (km) girilmemiş.');
      } else if (remaining <= 0) {
        w.add('Araç ekonomik ömrünü doldurmuş (kalan km ≤ 0).');
      } else {
        perKm = depreciable / remaining;
        perYear = perKm * i.monthlyKm * 12;
      }
      break;
    case DepMethod.yearly:
      unit = 'yıl';
      remaining = usingMarket ? i.lifeYears - i.ageYears : i.lifeYears;
      if (i.lifeYears <= 0) {
        w.add('Eksik bilgi: Ekonomik ömür (yıl) girilmemiş.');
      } else if (remaining <= 0) {
        w.add('Makine ekonomik ömrünü (yıl) doldurmuş.');
      } else {
        perYear = depreciable / remaining;
        perMonth = perYear / 12;
      }
      break;
    case DepMethod.fixedRate:
      unit = 'yıl';
      if (i.fixedRatePct <= 0 || i.fixedRatePct >= 100) {
        w.add('Sabit değer kaybı oranı %0 ile %100 arasında olmalı.');
      } else {
        // Azalan bakiyeler: bu yılın değer kaybı = değer × oran (satış değerinin altına inilmez)
        final loss = base * i.fixedRatePct / 100;
        perYear = (base - loss) < salvage ? (base - salvage).clamp(0, double.infinity).toDouble() : loss;
        perMonth = perYear / 12;
        remaining = 0;
      }
      break;
    case DepMethod.none:
      unit = '';
      break;
  }

  // Gelecek yıllar için tahmini değer tablosu (en fazla 15 yıl)
  if (base > 0 && i.method != DepMethod.none) {
    var v = base;
    for (var y = 1; y <= 15; y++) {
      double loss;
      if (i.method == DepMethod.fixedRate) {
        loss = v * i.fixedRatePct / 100;
      } else {
        loss = perYear;
      }
      if (v - loss < salvage) loss = (v - salvage) > 0 ? v - salvage : 0;
      if (loss <= 0) break;
      schedule.add([y.toDouble(), v, loss, v - loss]);
      v -= loss;
    }
  }

  return DepResult(
    baseValue: base,
    depreciableAmount: depreciable,
    perHour: perHour,
    perKm: perKm,
    perMonthFixed: perMonth,
    perYear: perYear,
    pastDepreciation: past,
    remainingLife: remaining,
    remainingUnit: unit,
    schedule: schedule,
    warnings: w.items,
  );
}
