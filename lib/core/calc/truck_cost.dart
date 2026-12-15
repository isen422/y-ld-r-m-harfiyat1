import 'calc_util.dart';
import 'depreciation.dart';
import 'machine_cost.dart';
import 'maintenance.dart';

/// Tek sefer tanımı
class TripSpec {
  final double goKm; // gidiş (dolu) km
  final double returnKm; // dönüş km
  final bool returnLoaded; // dönüş dolu mu
  final double loadMin;
  final double unloadMin;
  final double waitMin;
  final double goMin; // gidiş yol süresi
  final double returnMin; // dönüş yol süresi

  const TripSpec({
    this.goKm = 0,
    this.returnKm = 0,
    this.returnLoaded = false,
    this.loadMin = 0,
    this.unloadMin = 0,
    this.waitMin = 0,
    this.goMin = 0,
    this.returnMin = 0,
  });

  double get km => goKm + returnKm;
  double get idleMin => loadMin + unloadMin + waitMin;
  double get driveMin => goMin + returnMin;
  double get totalMin => idleMin + driveMin;
  bool get isDefined => km > 0 || totalMin > 0;

  factory TripSpec.fromMap(Map<String, dynamic> m) {
    final w = Warnings();
    return TripSpec(
      goKm: readNum(m, 'git_km', 'Gidiş mesafesi', w),
      returnKm: readNum(m, 'don_km', 'Dönüş mesafesi', w),
      returnLoaded: readBool(m, 'donus_dolu'),
      loadMin: readNum(m, 'yukleme_dk', 'Yükleme süresi', w),
      unloadMin: readNum(m, 'bosaltma_dk', 'Boşaltma süresi', w),
      waitMin: readNum(m, 'bekleme_dk', 'Bekleme süresi', w),
      goMin: readNum(m, 'gidis_dk', 'Gidiş yol süresi', w),
      returnMin: readNum(m, 'donus_dk', 'Dönüş yol süresi', w),
    );
  }
}

class TripResult {
  final double km;
  final double minutes;
  final double fuelLiters;
  final double fuelCost;
  final double kmVariableCost; // lastik, km bakım, km amortisman
  final double timeCost; // sabit giderlerin süre payı + saat bakım
  final double personnelShare;
  final double depreciationShare;
  final double tons; // taşınan ton
  final double m3; // taşınan m³
  final double tonKm;

  const TripResult({
    required this.km,
    required this.minutes,
    required this.fuelLiters,
    required this.fuelCost,
    required this.kmVariableCost,
    required this.timeCost,
    required this.personnelShare,
    required this.depreciationShare,
    required this.tons,
    required this.m3,
    required this.tonKm,
  });

  double get total => fuelCost + kmVariableCost + timeCost;
  double get perTon => sdiv(total, tons);
  double get perM3 => sdiv(total, m3);
  double get perTonKm => sdiv(total, tonKm);
}

/// Kamyon maliyet sonucu.
/// Sabit aylık giderler, belirli bir sefer için yalnızca SÜRE üzerinden dağıtılır;
/// km'ye bağlı giderler yalnızca km üzerinden eklenir. Böylece mükerrer dağıtım olmaz.
class TruckResult {
  final double fuelPrice;
  final double fuelLoaded; // L/100km
  final double fuelEmpty; // L/100km
  final double idleLph;
  final double monthlyKm;
  final double monthlyHours;
  final double monthlyTrips;
  final double workDays;
  final double capacityTon;
  final double capacityM3;

  // km başına değişken (yakıt hariç)
  final double tirePerKm;
  final double maintPerKm;
  final double depPerKm;
  final double maintPerHour; // motor saati periyotlu bakım

  // aylık sabit
  final double personnelMonthly;
  final double maintMonthly;
  final double adblueMonthly;
  final double inspectionMonthly;
  final double trafficInsMonthly;
  final double kaskoMonthly;
  final double mtvMonthly;
  final double repairMonthly;
  final double tollsMonthly;
  final double financeMonthly;
  final double otherMonthly;
  final double depMonthly;

  final double monthlyFuelLiters;
  final DepResult dep;
  final TripResult? trip;
  final List<CostLine> maintLines;
  final List<String> warnings;

  TruckResult({
    required this.fuelPrice,
    required this.fuelLoaded,
    required this.fuelEmpty,
    required this.idleLph,
    required this.monthlyKm,
    required this.monthlyHours,
    required this.monthlyTrips,
    required this.workDays,
    required this.capacityTon,
    required this.capacityM3,
    required this.tirePerKm,
    required this.maintPerKm,
    required this.depPerKm,
    required this.maintPerHour,
    required this.personnelMonthly,
    required this.maintMonthly,
    required this.adblueMonthly,
    required this.inspectionMonthly,
    required this.trafficInsMonthly,
    required this.kaskoMonthly,
    required this.mtvMonthly,
    required this.repairMonthly,
    required this.tollsMonthly,
    required this.financeMonthly,
    required this.otherMonthly,
    required this.depMonthly,
    required this.monthlyFuelLiters,
    required this.dep,
    required this.trip,
    required this.maintLines,
    required this.warnings,
  });

  double get variablePerKm => tirePerKm + maintPerKm + depPerKm;

  double get fixedMonthly =>
      personnelMonthly +
      maintMonthly +
      adblueMonthly +
      inspectionMonthly +
      trafficInsMonthly +
      kaskoMonthly +
      mtvMonthly +
      repairMonthly +
      tollsMonthly +
      financeMonthly +
      otherMonthly +
      depMonthly;

  /// Sabit giderin saatlik payı
  double get fixedPerHour => sdiv(fixedMonthly, monthlyHours);

  double get monthlyFuelCost => monthlyFuelLiters * fuelPrice;

  /// Aylık toplam maliyet
  double get monthly =>
      fixedMonthly + monthlyFuelCost + variablePerKm * monthlyKm + maintPerHour * monthlyHours;

  double get perKm => sdiv(monthly, monthlyKm);
  double get perHour => sdiv(monthly, monthlyHours);
  double get perMinute => perHour / 60;
  double get daily => sdiv(monthly, workDays);
  double get perTripAvg => sdiv(monthly, monthlyTrips);

  /// Yakıt maliyeti km başına (dolu/boş ortalaması, rölanti hariç)
  double get fuelPerKmAvg => sdiv(monthlyFuelCost, monthlyKm);

  double get personnelPerHour => sdiv(personnelMonthly, monthlyHours);
  double get depFixedPerHour => sdiv(depMonthly, monthlyHours);

  List<List<dynamic>> breakdown() => [
        ['Yakıt', monthlyFuelCost],
        ['Lastik', tirePerKm * monthlyKm],
        ['Bakım kalemleri (km periyotlu)', maintPerKm * monthlyKm],
        ['Bakım kalemleri (saat periyotlu)', maintPerHour * monthlyHours],
        ['Bakım kalemleri (ay periyotlu)', maintMonthly],
        ['Şoför / personel', personnelMonthly],
        ['AdBlue', adblueMonthly],
        ['Muayene', inspectionMonthly],
        ['Trafik sigortası', trafficInsMonthly],
        ['Kasko', kaskoMonthly],
        ['Motorlu taşıtlar vergisi', mtvMonthly],
        ['Tamir', repairMonthly],
        ['Otoyol / geçiş', tollsMonthly],
        ['Finansman / faiz', financeMonthly],
        ['Diğer', otherMonthly],
        ['Amortisman', depPerKm * monthlyKm + depMonthly],
      ];
}

TripResult calcTrip(TruckResult t, TripSpec s, {double? density}) {
  final loadedL = s.goKm * t.fuelLoaded / 100 +
      s.returnKm * (s.returnLoaded ? t.fuelLoaded : t.fuelEmpty) / 100;
  final idleL = t.idleLph * s.idleMin / 60;
  final liters = loadedL + idleL;
  final hours = s.totalMin / 60;
  final kmVar = s.km * t.variablePerKm;
  final timeCost = hours * (t.fixedPerHour + t.maintPerHour);
  final loads = s.returnLoaded ? 2.0 : 1.0;
  final tons = t.capacityTon * loads;
  double m3PerLoad = t.capacityM3;
  if (m3PerLoad <= 0 && density != null && density > 0) m3PerLoad = t.capacityTon / density;
  final tonKm = t.capacityTon * s.goKm + (s.returnLoaded ? t.capacityTon * s.returnKm : 0);
  return TripResult(
    km: s.km,
    minutes: s.totalMin,
    fuelLiters: liters,
    fuelCost: liters * t.fuelPrice,
    kmVariableCost: kmVar,
    timeCost: timeCost,
    personnelShare: hours * t.personnelPerHour,
    depreciationShare: hours * t.depFixedPerHour + s.km * t.depPerKm,
    tons: tons,
    m3: m3PerLoad * loads,
    tonKm: tonKm,
  );
}

/// Kamyon / tır maliyet hesabı.
TruckResult calcTruck(Map<String, dynamic> m, {required double globalFuelPrice, int? currentYear}) {
  final w = Warnings();
  final year = currentYear ?? DateTime.now().year;

  final fuelPrice = effectiveFuelPrice(m, globalFuelPrice);
  if (fuelPrice <= 0) w.add('Eksik bilgi: Mazot litre fiyatı girilmemiş.');
  final loaded = readNum(m, 'yakit_dolu', 'Dolu yakıt tüketimi (L/100 km)', w, required: true);
  var empty = readNum(m, 'yakit_bos', 'Boş yakıt tüketimi (L/100 km)', w);
  if (empty == 0 && loaded > 0) {
    w.add('Boş yakıt tüketimi girilmemiş; dolu tüketim kullanıldı.');
    empty = loaded;
  }
  final idle = readNum(m, 'rolanti_lph', 'Rölanti tüketimi (L/saat)', w);

  final monthlyKm = readNum(m, 'aylik_km', 'Aylık kilometre', w, required: true);
  final monthlyHours = readNum(m, 'aylik_saat', 'Aylık çalışma saati', w, required: true);
  final monthlyTrips = readNum(m, 'aylik_sefer', 'Aylık sefer sayısı', w, required: true);
  final workDays = readNum(m, 'aylik_gun', 'Aylık çalışma günü', w, required: true);
  final capTon = readNum(m, 'kapasite_ton', 'Taşıma kapasitesi (ton)', w, required: true);
  final capM3 = readNum(m, 'kapasite_m3', 'Kasa hacmi (m³)', w);

  final tireCount = readNum(m, 'lastik_adet', 'Lastik adedi', w, required: true);
  final tirePrice = readNum(m, 'lastik_fiyat', 'Lastik fiyatı', w, required: true);
  final tireLife = readNum(m, 'lastik_omur_km', 'Lastik kullanım ömrü (km)', w, required: true);
  final tirePerKm = sdiv(tireCount * tirePrice, tireLife);

  final maint = sumMaint(readMaintItems(m), w, allowKm: true);

  final personnel = readNum(m, 'operator_maas', 'Şoför maaşı', w, required: true) +
      readNum(m, 'sgk', 'SGK maliyeti', w, required: true) +
      readNum(m, 'yemek', 'Yemek gideri', w) +
      readNum(m, 'yol', 'Yol gideri', w) +
      readNum(m, 'fazla_mesai', 'Fazla mesai', w);

  final modelYear = readNum(m, 'model_yili', 'Model yılı', w);
  final age = modelYear > 0 ? (year - modelYear).toDouble() : 0.0;
  final dep = calcDepreciation(DepInput(
    method: depMethodFrom(readStr(m, 'amortisman_yontem', def: 'km')),
    useMarketValue: readStr(m, 'amortisman_baz', def: 'piyasa') != 'satin',
    purchasePrice: readNum(m, 'satin_alma', 'Satın alma bedeli', w),
    marketValue: readNum(m, 'piyasa_degeri', 'Güncel piyasa değeri', w),
    salvageValue: readNum(m, 'satis_degeri', 'Tahmini satış değeri', w),
    lifeKm: readNum(m, 'ekonomik_omur_km', 'Ekonomik ömür (km)', w),
    usedKm: readNum(m, 'guncel_km', 'Güncel kilometre', w),
    lifeHours: readNum(m, 'ekonomik_omur_saat', 'Ekonomik ömür (saat)', w),
    usedHours: readNum(m, 'guncel_saat', 'Güncel çalışma saati', w),
    lifeYears: readNum(m, 'ekonomik_omur_yil', 'Ekonomik ömür (yıl)', w),
    ageYears: age < 0 ? 0 : age,
    fixedRatePct: readNum(m, 'sabit_oran', 'Sabit değer kaybı oranı', w),
    monthlyHours: monthlyHours,
    monthlyKm: monthlyKm,
  ));
  for (final x in dep.warnings) {
    w.add(x);
  }
  // Saat bazlı amortisman kamyonda saatlik değişken olarak, yıllık/sabit aylık olarak eklenir.
  final depPerHourAsMonthly = dep.perHour * monthlyHours;

  final trip = TripSpec.fromMap(m);

  // Aylık yakıt: tanımlı sefer varsa sefer karışımına göre, yoksa dolu/boş ortalaması
  double monthlyLiters;
  if (trip.km > 0) {
    final tripL = trip.goKm * loaded / 100 +
        trip.returnKm * (trip.returnLoaded ? loaded : empty) / 100;
    final lPerKm = tripL / trip.km;
    final idleL = monthlyTrips * trip.idleMin / 60 * idle;
    monthlyLiters = monthlyKm * lPerKm + idleL;
  } else {
    monthlyLiters = monthlyKm * (loaded + empty) / 2 / 100;
  }

  final result = TruckResult(
    fuelPrice: fuelPrice,
    fuelLoaded: loaded,
    fuelEmpty: empty,
    idleLph: idle,
    monthlyKm: monthlyKm,
    monthlyHours: monthlyHours,
    monthlyTrips: monthlyTrips,
    workDays: workDays,
    capacityTon: capTon,
    capacityM3: capM3,
    tirePerKm: tirePerKm,
    maintPerKm: maint.perKm,
    depPerKm: dep.perKm,
    maintPerHour: maint.perHour,
    personnelMonthly: personnel,
    maintMonthly: maint.perMonth,
    adblueMonthly: readNum(m, 'adblue_aylik', 'AdBlue gideri', w),
    inspectionMonthly: readNum(m, 'muayene_yillik', 'Muayene gideri', w) / 12,
    trafficInsMonthly: readNum(m, 'trafik_yillik', 'Trafik sigortası', w, required: true) / 12,
    kaskoMonthly: readNum(m, 'kasko_yillik', 'Kasko', w) / 12,
    mtvMonthly: readNum(m, 'mtv_yillik', 'Motorlu taşıtlar vergisi', w) / 12,
    repairMonthly: readNum(m, 'tamir_aylik', 'Tamir giderleri', w),
    tollsMonthly: readNum(m, 'otoyol_aylik', 'Otoyol ve geçiş ücretleri', w),
    financeMonthly: readNum(m, 'faiz_aylik', 'Finansman giderleri', w),
    otherMonthly: readNum(m, 'diger_aylik', 'Diğer giderler', w),
    depMonthly: dep.perMonthFixed + depPerHourAsMonthly,
    monthlyFuelLiters: monthlyLiters,
    dep: dep,
    trip: null,
    maintLines: maint.lines,
    warnings: w.items,
  );

  if (!trip.isDefined) return result;
  if (trip.totalMin == 0) {
    w.add('Sefer süreleri girilmemiş; sabit giderlerin sefer payı hesaplanamadı.');
  }
  final density = readNum(m, 'yogunluk', 'Malzeme yoğunluğu', w);
  final tr = calcTrip(result, trip, density: density);
  return TruckResult(
    fuelPrice: result.fuelPrice,
    fuelLoaded: result.fuelLoaded,
    fuelEmpty: result.fuelEmpty,
    idleLph: result.idleLph,
    monthlyKm: result.monthlyKm,
    monthlyHours: result.monthlyHours,
    monthlyTrips: result.monthlyTrips,
    workDays: result.workDays,
    capacityTon: result.capacityTon,
    capacityM3: result.capacityM3,
    tirePerKm: result.tirePerKm,
    maintPerKm: result.maintPerKm,
    depPerKm: result.depPerKm,
    maintPerHour: result.maintPerHour,
    personnelMonthly: result.personnelMonthly,
    maintMonthly: result.maintMonthly,
    adblueMonthly: result.adblueMonthly,
    inspectionMonthly: result.inspectionMonthly,
    trafficInsMonthly: result.trafficInsMonthly,
    kaskoMonthly: result.kaskoMonthly,
    mtvMonthly: result.mtvMonthly,
    repairMonthly: result.repairMonthly,
    tollsMonthly: result.tollsMonthly,
    financeMonthly: result.financeMonthly,
    otherMonthly: result.otherMonthly,
    depMonthly: result.depMonthly,
    monthlyFuelLiters: result.monthlyFuelLiters,
    dep: result.dep,
    trip: tr,
    maintLines: result.maintLines,
    warnings: w.items,
  );
}
