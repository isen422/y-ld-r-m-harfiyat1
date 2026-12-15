import 'calc_util.dart';
import 'machine_cost.dart';
import 'truck_cost.dart';

/// Hafriyat birleşik maliyet sonucu.
///
/// Önemli: Birden fazla kamyon aynı anda çalıştığında kepçe maliyeti her kamyon
/// için ayrı ayrı EKLENMEZ. Kepçe süresi = işin toplam süresi × kepçe sayısı
/// (ya da yalnızca aktif yükleme süresi) olarak BİR KEZ hesaplanır.
class ExcavationResult {
  final double m3;
  final double tons;
  final double tonsPerTrip;
  final double m3PerTrip;
  final int trips;
  final double cycleMin;
  final double durationHours; // işin toplam süresi
  final double loaderActiveHours; // toplam aktif yükleme saati (tüm kepçeler)
  final double loaderSiteHours; // kepçe sahada kalış saati × kepçe sayısı
  final double loaderBilledHours;
  final double truckBilledHours; // kamyon sayısı × süre
  final String bottleneck;

  final double truckFuelLiters;
  final double loaderFuelLiters;
  final double truckCost;
  final double truckFuelCost;
  final double loaderCost;
  final double loaderFuelCost;
  final double dumpCost;
  final double mobilization;
  final double extraPersonnel;
  final double other;
  final double personnelTotal;
  final double depreciationTotal;
  final List<String> warnings;

  const ExcavationResult({
    required this.m3,
    required this.tons,
    required this.tonsPerTrip,
    required this.m3PerTrip,
    required this.trips,
    required this.cycleMin,
    required this.durationHours,
    required this.loaderActiveHours,
    required this.loaderSiteHours,
    required this.loaderBilledHours,
    required this.truckBilledHours,
    required this.bottleneck,
    required this.truckFuelLiters,
    required this.loaderFuelLiters,
    required this.truckCost,
    required this.truckFuelCost,
    required this.loaderCost,
    required this.loaderFuelCost,
    required this.dumpCost,
    required this.mobilization,
    required this.extraPersonnel,
    required this.other,
    required this.personnelTotal,
    required this.depreciationTotal,
    required this.warnings,
  });

  double get total => truckCost + loaderCost + dumpCost + mobilization + extraPersonnel + other;
  double get perTrip => sdiv(total, trips.toDouble()); // bir kamyon hafriyatın toplam maliyeti
  double get truckPerTrip => sdiv(truckCost, trips.toDouble());
  double get loaderPerTrip => sdiv(loaderCost, trips.toDouble());
  double get tripWithLoader => truckPerTrip + loaderPerTrip;
  double get perM3 => sdiv(total, m3);
  double get perTon => sdiv(total, tons);
  double get fuelLitersTotal => truckFuelLiters + loaderFuelLiters;
  double get fuelCostTotal => truckFuelCost + loaderFuelCost;
}

ExcavationResult calcExcavation(
  Map<String, dynamic> m, {
  required MachineResult? loader,
  required TruckResult? truck,
}) {
  final w = Warnings();
  var m3 = readNum(m, 'miktar_m3', 'Hafriyat miktarı (m³)', w);
  var tons = readNum(m, 'miktar_ton', 'Hafriyat miktarı (ton)', w);
  final density = readNum(m, 'yogunluk', 'Malzeme yoğunluğu (ton/m³)', w);
  if (m3 > 0 && tons == 0 && density > 0) tons = m3 * density;
  if (tons > 0 && m3 == 0 && density > 0) m3 = tons / density;
  if (m3 == 0 && tons == 0) w.add('Eksik bilgi: Hafriyat miktarı (m³ veya ton) girilmemiş.');
  if (density == 0 && (m3 == 0 || tons == 0)) {
    w.add('Eksik bilgi: Malzeme yoğunluğu girilmemiş; m³-ton dönüşümü yapılamadı.');
  }

  var capTon = readNum(m, 'kamyon_kapasite_ton', 'Kamyon kapasitesi (ton)', w);
  if (capTon == 0 && truck != null) capTon = truck.capacityTon;
  var capM3 = readNum(m, 'kamyon_kapasite_m3', 'Kamyon kasa hacmi (m³)', w);
  if (capM3 == 0 && truck != null) capM3 = truck.capacityM3;

  // Sefer başı yük: ağırlık ve hacim sınırından küçük olanı
  double tonsPerTrip = capTon;
  if (capM3 > 0 && density > 0) {
    final volLimit = capM3 * density;
    if (capTon == 0 || volLimit < capTon) tonsPerTrip = volLimit;
  }
  double m3PerTrip = density > 0 ? sdiv(tonsPerTrip, density) : capM3;

  final truckCount = readNum(m, 'kamyon_sayisi', 'Kamyon sayısı', w, required: true);
  final loaderCount = readNum(m, 'kepce_sayisi', 'Kepçe sayısı', w, required: true);
  final goKm = readNum(m, 'git_km', 'Tek yön taşıma mesafesi', w, required: true);
  final retKm = readNum(m, 'don_km', 'Dönüş mesafesi', w);
  final loadMin = readNum(m, 'yukleme_dk', 'Yükleme süresi', w, required: true);
  final unloadMin = readNum(m, 'bosaltma_dk', 'Boşaltma süresi', w);
  final goMin = readNum(m, 'gidis_dk', 'Gidiş yol süresi', w, required: true);
  final retMin = readNum(m, 'donus_dk', 'Dönüş yol süresi', w);
  final waitMin = readNum(m, 'bekleme_dk', 'Bekleme süresi', w);
  final override = readNum(m, 'sefer_sayisi', 'Toplam sefer sayısı', w);

  int trips;
  if (override > 0) {
    trips = override.ceil();
  } else if (tons > 0 && tonsPerTrip > 0) {
    trips = (tons / tonsPerTrip - 1e-9).ceil();
  } else if (m3 > 0 && m3PerTrip > 0) {
    trips = (m3 / m3PerTrip - 1e-9).ceil();
  } else {
    trips = 0;
    w.add('Sefer sayısı hesaplanamadı: kamyon kapasitesi veya miktar eksik.');
  }
  if (trips < 0) trips = 0;

  final cycle = loadMin + goMin + unloadMin + retMin + waitMin;
  // Saatlik sefer kapasiteleri
  final truckRate = cycle > 0 ? truckCount * 60 / cycle : 0.0;
  final loaderRate = loadMin > 0 ? loaderCount * 60 / loadMin : double.infinity;
  double rate;
  String bottleneck;
  if (loaderRate < truckRate) {
    rate = loaderRate;
    bottleneck = 'Kepçe (kamyonlar yükleme sırası bekler)';
  } else {
    rate = truckRate;
    bottleneck = 'Kamyon (kepçe kamyon bekler)';
  }
  final duration = rate > 0 && rate.isFinite ? trips / rate : 0.0;
  if (trips > 0 && duration == 0) w.add('Sefer süreleri / kamyon sayısı eksik; iş süresi hesaplanamadı.');

  final loaderActive = trips * loadMin / 60;
  final loaderSite = duration * loaderCount;
  final fullDuration = readBool(m, 'kepce_tum_sure', def: true);
  final loaderBilled = fullDuration ? loaderSite : loaderActive;
  final truckBilled = duration * truckCount;

  // --- Kamyon maliyeti ---
  double truckCost = 0, truckFuelL = 0, truckFuelCost = 0, truckPers = 0, truckDep = 0;
  if (truck == null) {
    w.add('Kamyon profili seçilmedi; kamyon maliyeti hesaplanmadı.');
  } else {
    final movingL = trips * (goKm * truck.fuelLoaded + retKm * truck.fuelEmpty) / 100;
    final movingMin = trips * (goMin + retMin);
    final idleMin = truckBilled * 60 - movingMin; // yükleme, boşaltma, bekleme ve sıra bekleme
    final idleL = truck.idleLph * (idleMin > 0 ? idleMin : 0) / 60;
    truckFuelL = movingL + idleL;
    truckFuelCost = truckFuelL * truck.fuelPrice;
    final km = trips * (goKm + retKm);
    truckCost = truckFuelCost +
        km * truck.variablePerKm +
        truckBilled * (truck.fixedPerHour + truck.maintPerHour);
    truckPers = truckBilled * truck.personnelPerHour;
    truckDep = km * truck.depPerKm + truckBilled * truck.depFixedPerHour;
    if (truck.monthlyHours == 0) w.add('Kamyon profilinde aylık çalışma saati yok; sabit giderler dağıtılamadı.');
  }

  // --- Kepçe maliyeti (bir kez) ---
  double loaderCost = 0, loaderFuelL = 0, loaderFuelCost = 0, loaderPers = 0, loaderDep = 0;
  if (loader == null) {
    w.add('Kepçe profili seçilmedi; kepçe maliyeti hesaplanmadı.');
  } else {
    // Yakıt yalnızca aktif yükleme süresinde; diğer giderler faturalanan sürede
    loaderFuelL = loader.fuelLph * loaderActive;
    loaderFuelCost = loaderFuelL * loader.fuelPrice;
    loaderCost = (loader.totalPerHour - loader.fuelPerHour) * loaderBilled + loaderFuelCost;
    loaderPers = loader.personnelPerHour * loaderBilled;
    loaderDep = loader.depreciationPerHour * loaderBilled;
  }

  final dumpPerTrip = readNum(m, 'dokum_sefer', 'Döküm sahası ücreti (sefer)', w);
  final dumpPerM3 = readNum(m, 'dokum_m3', 'Döküm sahası ücreti (m³)', w);
  final dump = dumpPerTrip * trips + dumpPerM3 * m3;
  final mob = readNum(m, 'nakliye', 'Makine nakliye ücreti', w);
  final extra = readNum(m, 'ilave_personel', 'İlave personel giderleri', w);
  final other = readNum(m, 'diger', 'Diğer giderler', w);

  return ExcavationResult(
    m3: m3,
    tons: tons,
    tonsPerTrip: tonsPerTrip,
    m3PerTrip: m3PerTrip,
    trips: trips,
    cycleMin: cycle,
    durationHours: duration,
    loaderActiveHours: loaderActive,
    loaderSiteHours: loaderSite,
    loaderBilledHours: loaderBilled,
    truckBilledHours: truckBilled,
    bottleneck: bottleneck,
    truckFuelLiters: truckFuelL,
    loaderFuelLiters: loaderFuelL,
    truckCost: truckCost,
    truckFuelCost: truckFuelCost,
    loaderCost: loaderCost,
    loaderFuelCost: loaderFuelCost,
    dumpCost: dump,
    mobilization: mob,
    extraPersonnel: extra,
    other: other,
    personnelTotal: truckPers + loaderPers + extra,
    depreciationTotal: truckDep + loaderDep,
    warnings: w.items,
  );
}
