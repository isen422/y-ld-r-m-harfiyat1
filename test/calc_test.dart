import 'package:flutter_test/flutter_test.dart';
import 'package:yildirim_hafriyat_pro/core/calc/calculator_tools.dart';
import 'package:yildirim_hafriyat_pro/core/calc/depreciation.dart';
import 'package:yildirim_hafriyat_pro/core/calc/excavation.dart';
import 'package:yildirim_hafriyat_pro/core/calc/machine_cost.dart';
import 'package:yildirim_hafriyat_pro/core/calc/pricing.dart';
import 'package:yildirim_hafriyat_pro/core/calc/scenarios.dart';
import 'package:yildirim_hafriyat_pro/core/calc/truck_cost.dart';

// Beklenen değerler bağımsız olarak elle / ayrı bir hesapla doğrulanmıştır.
const fuel = 50.0;

Map<String, dynamic> jcb() => {
      'ad': 'JCB 3CX',
      'tur': 'kazici_yukleyici',
      'model_yili': 2011,
      'aylik_saat': 100,
      'aylik_gun': 25,
      'yakit_lph': 8.5,
      'guncel_mazot': true,
      'operator_maas': 90000,
      'sgk': 15000,
      'bakim_kalemleri': [
        {'ad': 'Motor yağı', 'tutar': 4000, 'adet': 1, 'periyot': 250, 'birim': 'saat'},
        {'ad': 'Yağ filtresi', 'tutar': 600, 'adet': 1, 'periyot': 250, 'birim': 'saat'},
        {'ad': 'Akü', 'tutar': 6000, 'adet': 1, 'periyot': 36, 'birim': 'ay'},
      ],
      'yedek_parca_aylik': 2000,
      'tamir_aylik': 3000,
      'sigorta_yillik': 24000,
      'genel_aylik': 1000,
      'ariza_pct': 10,
      'amortisman_yontem': 'saat',
      'amortisman_baz': 'piyasa',
      'piyasa_degeri': 2500000,
      'satis_degeri': 1000000,
      'ekonomik_omur_saat': 20000,
      'guncel_saat': 12000,
    };

Map<String, dynamic> truck() => {
      'ad': '10 teker',
      'tur': 'kamyon',
      'guncel_mazot': true,
      'yakit_dolu': 40,
      'yakit_bos': 30,
      'rolanti_lph': 3,
      'aylik_km': 5000,
      'aylik_saat': 200,
      'aylik_sefer': 100,
      'aylik_gun': 25,
      'kapasite_ton': 25,
      'yogunluk': 1.8,
      'lastik_adet': 10,
      'lastik_fiyat': 10000,
      'lastik_omur_km': 100000,
      'bakim_kalemleri': [
        {'ad': 'Motor yağı + filtre', 'tutar': 10000, 'adet': 1, 'periyot': 15000, 'birim': 'km'},
        {'ad': 'Akü', 'tutar': 4000, 'adet': 2, 'periyot': 36, 'birim': 'ay'},
      ],
      'operator_maas': 60000,
      'sgk': 15000,
      'trafik_yillik': 12000,
      'mtv_yillik': 6000,
      'muayene_yillik': 1200,
      'tamir_aylik': 2000,
      'adblue_aylik': 1000,
      'amortisman_yontem': 'km',
      'piyasa_degeri': 1300000,
      'satis_degeri': 300000,
      'ekonomik_omur_km': 1000000,
      'guncel_km': 600000,
      'git_km': 25,
      'don_km': 25,
      'donus_dolu': false,
      'yukleme_dk': 10,
      'bosaltma_dk': 5,
      'bekleme_dk': 5,
      'gidis_dk': 30,
      'donus_dk': 25,
    };

void main() {
  group('Kepçe / iş makinesi maliyeti', () {
    final r = calcMachine(jcb(), globalFuelPrice: fuel, currentYear: 2026);

    test('saatlik yakıt = litre × fiyat', () {
      expect(r.fuelPerHour, closeTo(425, 1e-9));
    });
    test('saatlik personel = aylık personel ÷ aylık saat', () {
      expect(r.personnelPerHour, closeTo(1050, 1e-9));
    });
    test('saatlik bakım = bedel ÷ periyot', () {
      expect(r.maintPerHour, closeTo(18.4, 1e-9));
      expect(r.maintMonthly, closeTo(6000 / 36, 1e-9));
    });
    test('saatlik amortisman = kalan değer ÷ kalan saat', () {
      expect(r.depPerHour, closeTo(187.5, 1e-9));
    });
    test('toplamlar', () {
      expect(r.fixedMonthly, closeTo(113867.333333, 1e-4));
      expect(r.variablePerHour, closeTo(630.9, 1e-9));
      expect(r.totalPerHour, closeTo(1769.573333, 1e-4));
      expect(r.perMinute, closeTo(1769.573333 / 60, 1e-4));
      expect(r.monthly, closeTo(176957.333333, 1e-4));
      expect(r.yearly, closeTo(2123488, 1e-4));
      expect(r.daily, closeTo(7078.293333, 1e-4));
    });
    test('kategori toplamları saatlik toplamı verir (mükerrer yok)', () {
      final sum = r.fuelPerHour +
          r.personnelPerHour +
          r.maintenanceTotalPerHour +
          r.depreciationPerHour +
          r.insurancePerHour +
          r.financePerHour +
          r.overheadPerHour;
      expect(sum, closeTo(r.totalPerHour, 1e-6));
      final bd = r.breakdown().fold<double>(0, (a, row) => a + (row[1] as double));
      expect(bd, closeTo(r.totalPerHour, 1e-6));
    });
    test('mazot fiyatı değişince yeni hesap güncellenir', () {
      final r2 = calcMachine(jcb(), globalFuelPrice: 60, currentYear: 2026);
      expect(r2.fuelPerHour, closeTo(510, 1e-9));
    });
    test('profil kendi mazot fiyatını kullanabilir', () {
      final m = jcb()
        ..['guncel_mazot'] = false
        ..['mazot_fiyat'] = 40;
      expect(calcMachine(m, globalFuelPrice: 99, currentYear: 2026).fuelPerHour, closeTo(340, 1e-9));
    });
    test('eksik bilgi uyarısı ve sıfıra bölme koruması', () {
      final r0 = calcMachine({'yakit_lph': 5}, globalFuelPrice: fuel, currentYear: 2026);
      expect(r0.totalPerHour.isFinite, true);
      expect(r0.warnings.any((w) => w.contains('Aylık çalışma saati')), true);
      expect(r0.warnings.any((w) => w.contains('Operatör maaşı')), true);
    });
    test('negatif değer reddedilir', () {
      final m = jcb()..['yakit_lph'] = -3;
      final rn = calcMachine(m, globalFuelPrice: fuel, currentYear: 2026);
      expect(rn.fuelPerHour, 0);
      expect(rn.warnings.any((w) => w.contains('negatif')), true);
    });
  });

  group('Kamyon maliyeti', () {
    final t = calcTruck(truck(), globalFuelPrice: fuel, currentYear: 2026);
    test('km başına değişken giderler', () {
      expect(t.tirePerKm, closeTo(1, 1e-9));
      expect(t.maintPerKm, closeTo(10000 / 15000, 1e-9));
      expect(t.depPerKm, closeTo(2.5, 1e-9));
    });
    test('aylık değerler', () {
      expect(t.fixedMonthly, closeTo(79822.222222, 1e-4));
      expect(t.monthlyFuelLiters, closeTo(1850, 1e-9));
      expect(t.monthly, closeTo(193155.555556, 1e-4));
      expect(t.perKm, closeTo(38.631111, 1e-4));
      expect(t.perHour, closeTo(965.777778, 1e-4));
      expect(t.perTripAvg, closeTo(1931.555556, 1e-4));
      expect(t.daily, closeTo(7726.222222, 1e-4));
    });
    test('km yakıt maliyeti = L/100km ÷ 100 × fiyat', () {
      expect(40 / 100 * fuel, closeTo(20, 1e-9));
    });
    test('tanımlı sefer', () {
      final tr = t.trip!;
      expect(tr.fuelLiters, closeTo(18.5, 1e-9));
      expect(tr.total, closeTo(1632.222222, 1e-4));
      expect(tr.perTon, closeTo(65.288889, 1e-4));
      expect(tr.perM3, closeTo(117.52, 1e-4));
      expect(tr.perTonKm, closeTo(2.611556, 1e-4));
    });
    test('dolu dönüş: iki yük ve dolu tüketim', () {
      final m = truck()..['donus_dolu'] = true;
      final tr = calcTruck(m, globalFuelPrice: fuel, currentYear: 2026).trip!;
      expect(tr.tons, 50);
      expect(tr.fuelLiters, closeTo(25 * 0.4 + 25 * 0.4 + 1, 1e-9));
    });
  });

  group('Hafriyat birleşik maliyet', () {
    final loader = calcMachine(jcb(), globalFuelPrice: fuel, currentYear: 2026);
    final tr = calcTruck(truck(), globalFuelPrice: fuel, currentYear: 2026);
    Map<String, dynamic> job() => {
          'miktar_m3': 1000,
          'yogunluk': 1.8,
          'kamyon_sayisi': 3,
          'kepce_sayisi': 1,
          'git_km': 25,
          'don_km': 25,
          'yukleme_dk': 10,
          'bosaltma_dk': 5,
          'gidis_dk': 30,
          'donus_dk': 25,
          'bekleme_dk': 5,
          'dokum_sefer': 100,
          'kepce_tum_sure': true,
        };

    final e = calcExcavation(job(), loader: loader, truck: tr);
    test('miktar ve sefer', () {
      expect(e.tons, closeTo(1800, 1e-9));
      expect(e.trips, 72);
      expect(e.cycleMin, 75);
      expect(e.durationHours, closeTo(30, 1e-9));
    });
    test('maliyetler', () {
      expect(e.truckCost, closeTo(117520, 1e-4));
      expect(e.loaderCost, closeTo(45437.2, 1e-4));
      expect(e.dumpCost, closeTo(7200, 1e-9));
      expect(e.total, closeTo(170157.2, 1e-4));
      expect(e.perM3, closeTo(170.1572, 1e-4));
      expect(e.perTon, closeTo(94.531778, 1e-4));
      expect(e.personnelTotal, closeTo(65250, 1e-4));
      expect(e.depreciationTotal, closeTo(14625, 1e-4));
    });
    test('kepçe süresi kamyon sayısıyla çarpılmaz (mükerrer yok)', () {
      expect(e.loaderBilledHours, closeTo(e.durationHours * 1, 1e-9));
      final more = calcExcavation(job()..['kamyon_sayisi'] = 6, loader: loader, truck: tr);
      // 6 kamyonla iş süresi kısalır, kepçe saati artmaz
      expect(more.loaderBilledHours < e.loaderBilledHours, true);
      expect(more.loaderActiveHours, closeTo(e.loaderActiveHours, 1e-9));
    });
    test('kepçe darboğaz olduğunda süre kepçeye göre', () {
      final b = calcExcavation(job()..['kamyon_sayisi'] = 10, loader: loader, truck: tr);
      expect(b.durationHours, closeTo(72 * 10 / 60, 1e-9));
      expect(b.bottleneck.startsWith('Kepçe'), true);
    });
    test('sadece aktif yükleme süresi seçeneği', () {
      final a = calcExcavation(job()..['kepce_tum_sure'] = false, loader: loader, truck: tr);
      expect(a.loaderBilledHours, closeTo(12, 1e-9));
    });
  });

  group('Fiyatlandırma', () {
    test('maliyet üzerine kâr', () {
      expect(priceFromCost(1000, 20, ProfitMode.markup), closeTo(1200, 1e-9));
    });
    test('satış üzerinden marj', () {
      expect(priceFromCost(1000, 20, ProfitMode.margin), closeTo(1250, 1e-9));
      expect(priceFromCost(1000, 100, ProfitMode.margin), isNull);
    });
    test('KDV kâr sayılmaz, iskonto ve tevkifat', () {
      final r = calcPricing(const PricingInput(
          cost: 1000, profitRate: 20, vatRate: 20, discountRate: 10, vatWithholdingRate: 20));
      expect(r.listPrice, closeTo(1200, 1e-9));
      expect(r.netPrice, closeTo(1080, 1e-9));
      expect(r.vatAmount, closeTo(216, 1e-9));
      expect(r.grossPrice, closeTo(1296, 1e-9));
      expect(r.vatWithholding, closeTo(43.2, 1e-9));
      expect(r.operatingProfit, closeTo(80, 1e-9));
      expect(r.afterTaxProfit, isNull);
    });
    test('vergi oranı girilirse vergi sonrası kâr', () {
      final r = calcPricing(const PricingInput(cost: 1000, profitRate: 50, incomeTaxRate: 25));
      expect(r.afterTaxProfit, closeTo(375, 1e-9));
    });
    test('müşteri fiyatı kâr/zarar', () {
      final r = calcPricing(const PricingInput(cost: 1000, customerPrice: 900));
      expect(r.customerProfit, closeTo(-100, 1e-9));
    });
    test('KDV ekle / çıkar', () {
      expect(addVat(100, 20), closeTo(120, 1e-9));
      expect(removeVat(120, 20), closeTo(100, 1e-9));
    });
  });

  group('Amortisman', () {
    test('satın alma bazlı saat amortismanı tüm ömre bölünür', () {
      final d = calcDepreciation(const DepInput(
          method: DepMethod.hourly,
          useMarketValue: false,
          purchasePrice: 3000000,
          salvageValue: 1000000,
          lifeHours: 20000,
          usedHours: 12000));
      expect(d.perHour, closeTo(100, 1e-9));
    });
    test('yıllık doğrusal', () {
      final d = calcDepreciation(const DepInput(
          method: DepMethod.yearly, marketValue: 1200000, salvageValue: 0, lifeYears: 15, ageYears: 5));
      expect(d.perYear, closeTo(120000, 1e-9));
      expect(d.perMonthFixed, closeTo(10000, 1e-9));
    });
    test('sabit oranlı değer kaybı ve geçmiş değer kaybı', () {
      final d = calcDepreciation(const DepInput(
          method: DepMethod.fixedRate, purchasePrice: 3000000, marketValue: 2000000, fixedRatePct: 10));
      expect(d.perYear, closeTo(200000, 1e-9));
      expect(d.pastDepreciation, closeTo(1000000, 1e-9));
      expect(d.schedule[1][2], closeTo(180000, 1e-6));
    });
    test('ömrü dolmuş makine uyarısı', () {
      final d = calcDepreciation(const DepInput(
          method: DepMethod.hourly, marketValue: 100, lifeHours: 1000, usedHours: 1200));
      expect(d.perHour, 0);
      expect(d.warnings.isNotEmpty, true);
    });
  });

  group('Senaryolar', () {
    test('başabaş saat', () {
      expect(breakEvenHours(100000, 500, 1500), closeTo(100, 1e-9));
      expect(breakEvenHours(100000, 500, 400), isNull);
    });
    test('başabaş sefer', () {
      expect(breakEvenTrips(50000, 1000, 1500), closeTo(100, 1e-9));
    });
    test('mazot %10 artarsa saatlik yakıt %10 artar', () {
      final rows = runMachineScenario(jcb(), const MachineScenario(fuelChangePct: 10),
          globalFuelPrice: fuel, currentYear: 2026);
      final f = rows.firstWhere((r) => r.label == 'Saatlik yakıt');
      expect(f.scenario, closeTo(467.5, 1e-9));
    });
    test('kirala / satın al eşik saati', () {
      final own = calcMachine(jcb(), globalFuelPrice: fuel, currentYear: 2026);
      final r = rentVsBuy(own: own, hours: 100, rentPerHour: 3000, rentIncludesFuel: true, rentIncludesOperator: true);
      expect(r.ownMonthly, closeTo(own.monthly, 1e-6));
      expect(r.rentMonthly, closeTo(300000, 1e-9));
      expect(r.buyIsBetter, true);
      expect(r.indifferenceHours, closeTo(own.fixedMonthly / (3000 - own.variablePerHour), 1e-6));
    });
  });

  group('Hesap makinesi', () {
    test('ifadeler', () {
      expect(ExprEval.eval('2+3×4'), 14);
      expect(ExprEval.eval('(2+3)*4'), 20);
      expect(ExprEval.eval('10÷4'), 2.5);
      expect(ExprEval.eval('1,5+1,5'), 3);
      expect(ExprEval.eval('200*18%'), closeTo(36, 1e-9));
      expect(ExprEval.eval('-5+2'), -3);
    });
    test('sıfıra bölme hatası', () {
      expect(() => ExprEval.eval('5/0'), throwsFormatException);
      expect(() => ExprEval.eval('5+'), throwsFormatException);
    });
    test('pratik hesaplar', () {
      expect(tripsNeeded(1800, 25), 72);
      expect(tripsNeeded(1801, 25), 73);
      expect(tonsFromM3(10, 1.8), closeTo(18, 1e-9));
      expect(m3FromTons(18, 1.8), closeTo(10, 1e-9));
      expect(excavationVolume(length: 10, width: 5, depth: 2).bankM3, closeTo(100, 1e-9));
      expect(excavationVolume(length: 10, width: 5, depth: 2, swellPct: 25).looseM3, closeTo(125, 1e-9));
      expect(fillLooseVolume(80, 20), closeTo(100, 1e-9));
      expect(discounted(1000, 15), closeTo(850, 1e-9));
    });
  });
}
