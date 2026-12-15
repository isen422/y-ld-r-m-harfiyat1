import 'calc/finance.dart';
import 'calc/machine_cost.dart';
import 'calc/truck_cost.dart';
import 'db.dart';
import 'models.dart';
import 'settings.dart';

FinanceSummary cashFor(Period p) => cashSummary(
      p: p,
      kasa: Db.I.list(T.kasa),
      fuel: Db.I.list(T.yakit),
      maint: Db.I.list(T.bakim),
      staffPayments: Db.I.list(T.personelOdeme),
    );

/// Tüm makinelerin aylık amortisman toplamı (kâr-zarara isteğe bağlı eklenir)
double monthlyDepreciationTotal() {
  var sum = 0.0;
  final fp = S.fuelPrice;
  for (final m in Db.I.list(T.makine)) {
    if (isTruckType(m.s('tur'))) {
      final c = calcTruck(m.data, globalFuelPrice: fp);
      sum += c.depPerKm * c.monthlyKm + c.depMonthly;
    } else {
      final c = calcMachine(m.data, globalFuelPrice: fp);
      sum += c.depPerHour * c.monthlyHours + c.depMonthly;
    }
  }
  return sum;
}

ProfitLoss plFor(Period p, {bool withDepreciation = false}) => profitLoss(
      p: p,
      jobs: Db.I.list(T.isKaydi),
      kasa: Db.I.list(T.kasa),
      fuel: Db.I.list(T.yakit),
      maint: Db.I.list(T.bakim),
      staffPayments: Db.I.list(T.personelOdeme),
      monthlyDepreciation: withDepreciation ? monthlyDepreciationTotal() : 0,
    );

DebtSummary debtsNow() => debtSummary(
      jobs: Db.I.list(T.isKaydi),
      kasa: Db.I.list(T.kasa),
      ab: Db.I.list(T.alacakBorc),
      staff: Db.I.list(T.personel),
      staffPayments: Db.I.list(T.personelOdeme),
      now: DateTime.now(),
    );

Map<String, double> balancesNow() => cashBalances(
      openingCash: S.n('kasa_acilis_nakit'),
      openingBank: S.n('kasa_acilis_banka'),
      allTime: cashFor(Period.all()),
    );

/// Araç / makine bazında kârlılık: işlerde atanan araçlar arasında iş kârı eşit bölünür.
Map<String, double> profitByVehicle() {
  final res = <String, double>{};
  for (final j in Db.I.list(T.isKaydi)) {
    if (!jobCompleted(j)) continue;
    final araclar = j['araclar'];
    if (araclar is! List || araclar.isEmpty) continue;
    final share = jobProfit(j) / araclar.length;
    for (final a in araclar) {
      res[a.toString()] = (res[a.toString()] ?? 0) + share;
    }
  }
  return res;
}
