import 'calc_util.dart';
import 'depreciation.dart';
import 'maintenance.dart';

/// Mazot fiyatını belirler: profil "güncel mazot fiyatını kullan" ise genel ayar,
/// değilse profilde kayıtlı fiyat.
double effectiveFuelPrice(Map<String, dynamic> m, double globalFuelPrice) {
  final useGlobal = readBool(m, 'guncel_mazot', def: true);
  if (useGlobal) return globalFuelPrice;
  final w = Warnings();
  return readNum(m, 'mazot_fiyat', 'Mazot fiyatı', w);
}

/// İş makinesi (kepçe, ekskavatör, loder vb.) maliyet sonucu.
/// Tüm saatlik bileşenler TL/saat'tir. Sabit aylık giderler aylık çalışma
/// saatine YALNIZCA BİR KEZ dağıtılır.
class MachineResult {
  final double monthlyHours;
  final double yearlyHours;
  final double dailyHours;
  final double fuelPrice;
  final double fuelLph;

  // Değişken (saat başına)
  final double fuelPerHour;
  final double maintPerHour; // saat periyotlu bakım kalemleri
  final double depPerHour; // saat bazlı amortisman

  // Sabit (aylık)
  final double personnelMonthly;
  final double maintMonthly; // ay periyotlu bakım kalemleri
  final double sparePartsMonthly;
  final double repairMonthly;
  final double insuranceMonthly;
  final double financeMonthly;
  final double overheadMonthly;
  final double depMonthly; // yıllık / sabit oranlı amortisman
  final double contingencyMonthly; // beklenmedik arıza payı (aylık eşdeğer)

  final DepResult dep;
  final List<CostLine> maintLines;
  final List<String> warnings;

  MachineResult({
    required this.monthlyHours,
    required this.yearlyHours,
    required this.dailyHours,
    required this.fuelPrice,
    required this.fuelLph,
    required this.fuelPerHour,
    required this.maintPerHour,
    required this.depPerHour,
    required this.personnelMonthly,
    required this.maintMonthly,
    required this.sparePartsMonthly,
    required this.repairMonthly,
    required this.insuranceMonthly,
    required this.financeMonthly,
    required this.overheadMonthly,
    required this.depMonthly,
    required this.contingencyMonthly,
    required this.dep,
    required this.maintLines,
    required this.warnings,
  });

  double _ph(double monthly) => sdiv(monthly, monthlyHours);

  /// Saat başına değişken gider
  double get variablePerHour => fuelPerHour + maintPerHour + depPerHour;

  /// Aylık sabit gider toplamı
  double get fixedMonthly =>
      personnelMonthly +
      maintMonthly +
      sparePartsMonthly +
      repairMonthly +
      insuranceMonthly +
      financeMonthly +
      overheadMonthly +
      depMonthly +
      contingencyMonthly;

  /// Saatlik toplam gerçek maliyet = değişken + sabit/aylık saat
  double get totalPerHour => variablePerHour + _ph(fixedMonthly);
  double get perMinute => totalPerHour / 60;
  double get daily => totalPerHour * dailyHours;
  double get monthly => fixedMonthly + variablePerHour * monthlyHours;
  double get yearly => fixedMonthly * 12 + variablePerHour * yearlyHours;

  // Kategori bazında saatlik maliyetler (hepsinin toplamı = totalPerHour)
  double get personnelPerHour => _ph(personnelMonthly);
  double get maintenanceTotalPerHour =>
      maintPerHour + _ph(maintMonthly + sparePartsMonthly + repairMonthly + contingencyMonthly);
  double get depreciationPerHour => depPerHour + _ph(depMonthly);
  double get insurancePerHour => _ph(insuranceMonthly);
  double get financePerHour => _ph(financeMonthly);
  double get overheadPerHour => _ph(overheadMonthly);

  /// Başabaş saatlik fiyat (KDV hariç) = toplam saatlik maliyet
  double get breakEvenPerHour => totalPerHour;

  /// Döküm tablosu: [etiket, saatlik, aylık]
  List<List<dynamic>> breakdown() => [
        ['Yakıt', fuelPerHour, fuelPerHour * monthlyHours],
        ['Personel', personnelPerHour, personnelMonthly],
        ['Bakım kalemleri (saat periyotlu)', maintPerHour, maintPerHour * monthlyHours],
        ['Bakım kalemleri (ay periyotlu)', _ph(maintMonthly), maintMonthly],
        ['Yedek parça', _ph(sparePartsMonthly), sparePartsMonthly],
        ['Tamir ve bakım', _ph(repairMonthly), repairMonthly],
        ['Beklenmedik arıza payı', _ph(contingencyMonthly), contingencyMonthly],
        ['Sigorta', insurancePerHour, insuranceMonthly],
        ['Finansman / kredi faizi', financePerHour, financeMonthly],
        ['Genel işletme gideri', overheadPerHour, overheadMonthly],
        ['Amortisman', depreciationPerHour, depPerHour * monthlyHours + depMonthly],
      ];
}

/// İş makinesi maliyet hesabı. [m] makine profili verisi.
MachineResult calcMachine(Map<String, dynamic> m, {required double globalFuelPrice, int? currentYear}) {
  final w = Warnings();
  final year = currentYear ?? DateTime.now().year;

  final monthlyHours = readNum(m, 'aylik_saat', 'Aylık çalışma saati', w, required: true);
  var yearlyHours = readNum(m, 'yillik_saat', 'Yıllık çalışma saati', w);
  if (yearlyHours == 0) yearlyHours = monthlyHours * 12;
  final workDays = readNum(m, 'aylik_gun', 'Aylık çalışma günü', w, required: true);
  final dailyHours = sdiv(monthlyHours, workDays);

  final fuelPrice = effectiveFuelPrice(m, globalFuelPrice);
  if (fuelPrice <= 0) w.add('Eksik bilgi: Mazot litre fiyatı girilmemiş.');
  final lph = readNum(m, 'yakit_lph', 'Saatlik mazot tüketimi', w, required: true);
  final fuelPerHour = lph * fuelPrice;

  final personnel = readNum(m, 'operator_maas', 'Operatör maaşı', w, required: true) +
      readNum(m, 'sgk', 'İşveren SGK maliyeti', w, required: true) +
      readNum(m, 'yemek', 'Yemek gideri', w) +
      readNum(m, 'yol', 'Yol gideri', w) +
      readNum(m, 'fazla_mesai', 'Fazla mesai', w);

  final maint = sumMaint(readMaintItems(m), w, allowKm: false);
  final spare = readNum(m, 'yedek_parca_aylik', 'Yedek parça gideri', w);
  final repair = readNum(m, 'tamir_aylik', 'Tamir ve bakım gideri', w);
  final insurance = readNum(m, 'sigorta_yillik', 'Sigorta gideri', w) / 12;
  final finance = readNum(m, 'faiz_aylik', 'Finansman / kredi faizi', w);
  final overhead = readNum(m, 'genel_aylik', 'Genel işletme gideri', w);
  final contPct = readNum(m, 'ariza_pct', 'Beklenmedik arıza payı', w);

  // Arıza payı: bakım-onarım giderlerinin yüzdesi (aylık eşdeğer)
  final maintMonthlyEq = maint.perHour * monthlyHours + maint.perMonth + spare + repair;
  final contingency = maintMonthlyEq * contPct / 100;

  final modelYear = readNum(m, 'model_yili', 'Model yılı', w);
  final age = modelYear > 0 ? (year - modelYear).toDouble() : 0.0;
  final dep = calcDepreciation(DepInput(
    method: depMethodFrom(readStr(m, 'amortisman_yontem', def: 'saat')),
    useMarketValue: readStr(m, 'amortisman_baz', def: 'piyasa') != 'satin',
    purchasePrice: readNum(m, 'satin_alma', 'Satın alma bedeli', w),
    marketValue: readNum(m, 'piyasa_degeri', 'Güncel piyasa değeri', w),
    salvageValue: readNum(m, 'satis_degeri', 'Tahmini satış değeri', w),
    lifeHours: readNum(m, 'ekonomik_omur_saat', 'Ekonomik ömür (saat)', w),
    usedHours: readNum(m, 'guncel_saat', 'Güncel çalışma saati', w),
    lifeYears: readNum(m, 'ekonomik_omur_yil', 'Ekonomik ömür (yıl)', w),
    ageYears: age < 0 ? 0 : age,
    fixedRatePct: readNum(m, 'sabit_oran', 'Sabit değer kaybı oranı', w),
    monthlyHours: monthlyHours,
  ));
  for (final x in dep.warnings) {
    w.add(x);
  }
  if (monthlyHours == 0) {
    w.add('Aylık çalışma saati 0 olduğu için sabit giderler saate dağıtılamadı.');
  }

  return MachineResult(
    monthlyHours: monthlyHours,
    yearlyHours: yearlyHours,
    dailyHours: dailyHours,
    fuelPrice: fuelPrice,
    fuelLph: lph,
    fuelPerHour: fuelPerHour,
    maintPerHour: maint.perHour,
    depPerHour: dep.perHour,
    personnelMonthly: personnel,
    maintMonthly: maint.perMonth,
    sparePartsMonthly: spare,
    repairMonthly: repair,
    insuranceMonthly: insurance,
    financeMonthly: finance,
    overheadMonthly: overhead,
    depMonthly: dep.perMonthFixed,
    contingencyMonthly: contingency,
    dep: dep,
    maintLines: maint.lines,
    warnings: w.items,
  );
}
