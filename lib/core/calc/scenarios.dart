import 'calc_util.dart';
import 'machine_cost.dart';
import 'truck_cost.dart';

/// Başabaş çalışma saati: aylık sabit gider ÷ (saatlik fiyat − saatlik değişken gider).
/// Fiyat değişken gideri karşılamıyorsa null.
double? breakEvenHours(double fixedMonthly, double variablePerHour, double pricePerHour) {
  final contribution = pricePerHour - variablePerHour;
  if (contribution <= 0) return null;
  return fixedMonthly / contribution;
}

/// Başabaş sefer sayısı: aylık sabit gider ÷ (sefer fiyatı − sefer başı değişken gider)
double? breakEvenTrips(double fixedMonthly, double variablePerTrip, double pricePerTrip) {
  final contribution = pricePerTrip - variablePerTrip;
  if (contribution <= 0) return null;
  return fixedMonthly / contribution;
}

/// Haritanın derin kopyası (senaryo hesaplarında orijinal profili değiştirmemek için)
Map<String, dynamic> cloneMap(Map<String, dynamic> m) {
  final r = <String, dynamic>{};
  m.forEach((k, v) {
    if (v is Map) {
      r[k] = cloneMap(Map<String, dynamic>.from(v));
    } else if (v is List) {
      r[k] = v.map((e) => e is Map ? cloneMap(Map<String, dynamic>.from(e)) : e).toList();
    } else {
      r[k] = v;
    }
  });
  return r;
}

class ScenarioRow {
  final String label;
  final double base;
  final double scenario;
  const ScenarioRow(this.label, this.base, this.scenario);
  double get diff => scenario - base;
  double get diffPct => sdiv(diff, base) * 100;
}

/// İş makinesi duyarlılık senaryoları
class MachineScenario {
  final double fuelChangePct; // mazot fiyatı değişimi %
  final double hoursChangePct; // aylık çalışma saati değişimi %
  final double salaryChangePct; // maaş değişimi %
  const MachineScenario({this.fuelChangePct = 0, this.hoursChangePct = 0, this.salaryChangePct = 0});
}

List<ScenarioRow> runMachineScenario(Map<String, dynamic> profile, MachineScenario s,
    {required double globalFuelPrice, int? currentYear}) {
  final base = calcMachine(profile, globalFuelPrice: globalFuelPrice, currentYear: currentYear);
  final p = cloneMap(profile);
  final w = Warnings();
  // Mazot: profil genel fiyatı kullanıyorsa genel fiyat değişir
  double gfp = globalFuelPrice;
  if (readBool(p, 'guncel_mazot', def: true)) {
    gfp = globalFuelPrice * (1 + s.fuelChangePct / 100);
  } else {
    p['mazot_fiyat'] = readNum(p, 'mazot_fiyat', '', w) * (1 + s.fuelChangePct / 100);
  }
  p['aylik_saat'] = readNum(p, 'aylik_saat', '', w) * (1 + s.hoursChangePct / 100);
  if (readNum(p, 'yillik_saat', '', w) > 0) {
    p['yillik_saat'] = readNum(p, 'yillik_saat', '', w) * (1 + s.hoursChangePct / 100);
  }
  for (final k in ['operator_maas', 'sgk']) {
    p[k] = readNum(p, k, '', w) * (1 + s.salaryChangePct / 100);
  }
  final sc = calcMachine(p, globalFuelPrice: gfp, currentYear: currentYear);
  return [
    ScenarioRow('Saatlik maliyet', base.totalPerHour, sc.totalPerHour),
    ScenarioRow('Aylık maliyet', base.monthly, sc.monthly),
    ScenarioRow('Yıllık maliyet', base.yearly, sc.yearly),
    ScenarioRow('Saatlik yakıt', base.fuelPerHour, sc.fuelPerHour),
    ScenarioRow('Saatlik personel', base.personnelPerHour, sc.personnelPerHour),
  ];
}

/// Kamyon sefer / mazot senaryosu
List<ScenarioRow> runTruckScenario(Map<String, dynamic> profile,
    {double fuelChangePct = 0, double tripsChangePct = 0, double salaryChangePct = 0,
    required double globalFuelPrice, int? currentYear}) {
  final base = calcTruck(profile, globalFuelPrice: globalFuelPrice, currentYear: currentYear);
  final p = cloneMap(profile);
  final w = Warnings();
  double gfp = globalFuelPrice;
  if (readBool(p, 'guncel_mazot', def: true)) {
    gfp = globalFuelPrice * (1 + fuelChangePct / 100);
  } else {
    p['mazot_fiyat'] = readNum(p, 'mazot_fiyat', '', w) * (1 + fuelChangePct / 100);
  }
  // Sefer sayısı artarsa km ve saat de orantılı artar
  final f = 1 + tripsChangePct / 100;
  for (final k in ['aylik_sefer', 'aylik_km', 'aylik_saat']) {
    p[k] = readNum(p, k, '', w) * f;
  }
  for (final k in ['operator_maas', 'sgk']) {
    p[k] = readNum(p, k, '', w) * (1 + salaryChangePct / 100);
  }
  final sc = calcTruck(p, globalFuelPrice: gfp, currentYear: currentYear);
  return [
    ScenarioRow('Sefer başına maliyet (ort.)', base.perTripAvg, sc.perTripAvg),
    ScenarioRow('Km başına maliyet', base.perKm, sc.perKm),
    ScenarioRow('Saatlik maliyet', base.perHour, sc.perHour),
    ScenarioRow('Aylık toplam maliyet', base.monthly, sc.monthly),
  ];
}

/// Kiralama mı satın alma mı?
class RentVsBuyResult {
  final double hours;
  final double ownMonthly;
  final double rentMonthly;
  final double? indifferenceHours; // iki seçeneğin eşit olduğu aylık saat
  const RentVsBuyResult(this.hours, this.ownMonthly, this.rentMonthly, this.indifferenceHours);
  bool get buyIsBetter => ownMonthly < rentMonthly;
  double get difference => (rentMonthly - ownMonthly).abs();
}

RentVsBuyResult rentVsBuy({
  required MachineResult own,
  required double hours,
  required double rentPerHour,
  required bool rentIncludesFuel,
  required bool rentIncludesOperator,
  double rentFixedMonthly = 0,
}) {
  final ownMonthly = own.fixedMonthly + own.variablePerHour * hours;
  final rentVarPerHour = rentPerHour + (rentIncludesFuel ? 0 : own.fuelPerHour);
  final rentFixed = rentFixedMonthly + (rentIncludesOperator ? 0 : own.personnelMonthly);
  final rentMonthly = rentFixed + rentVarPerHour * hours;
  // own.fixed + own.var*h = rentFixed + rentVar*h => h = (own.fixed - rentFixed)/(rentVar - own.var)
  final denom = rentVarPerHour - own.variablePerHour;
  double? ind;
  if (denom != 0) {
    final h = (own.fixedMonthly - rentFixed) / denom;
    if (h > 0) ind = h;
  }
  return RentVsBuyResult(hours, ownMonthly, rentMonthly, ind);
}
