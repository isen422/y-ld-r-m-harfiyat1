import '../models.dart';
import 'calc_util.dart';

/// Kâr-zarar hesabına GİRMEYEN kasa gider kategorileri (gider değil, nakit çıkışıdır).
const Set<String> nonExpenseCategories = {
  'Kredi anapara ödemesi',
  'KDV ödemesi',
  'Makine / araç alımı (yatırım)',
  'Ortak / şahsi çekiş',
};

const List<String> incomeCategories = [
  'İş tahsilatı',
  'Makine kira geliri',
  'Hurda / makine satışı',
  'Diğer gelir',
];

const List<String> expenseCategories = [
  'Mazot',
  'Personel',
  'Tamir',
  'Yedek parça',
  'Vergi (MTV, gelir vb.)',
  'Kredi faizi',
  'Kredi anapara ödemesi',
  'Sigorta',
  'Kira',
  'Döküm sahası',
  'Otoyol / geçiş',
  'KDV ödemesi',
  'Makine / araç alımı (yatırım)',
  'Ortak / şahsi çekiş',
  'Diğer gider',
];

const List<String> paymentMethods = ['Nakit', 'Banka', 'Kredi kartı'];

/// Tarih aralığı [start, end)
class Period {
  final DateTime start;
  final DateTime end;
  final String label;
  const Period(this.start, this.end, this.label);

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  /// Aralıktaki ay sayısı (kesirli, gün bazlı)
  double get months => end.difference(start).inHours / 24 / 30.4375;

  static Period day(DateTime now) {
    final s = DateTime(now.year, now.month, now.day);
    return Period(s, s.add(const Duration(days: 1)), 'Bugün');
  }

  static Period week(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final s = today.subtract(Duration(days: today.weekday - 1));
    return Period(s, s.add(const Duration(days: 7)), 'Bu hafta');
  }

  static Period month(DateTime now) =>
      Period(DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 1), 'Bu ay');

  static Period year(DateTime now) => Period(DateTime(now.year, 1, 1), DateTime(now.year + 1, 1, 1), 'Bu yıl');

  static Period all() => Period(DateTime(1900), DateTime(3000), 'Tüm zamanlar');
}

/// Yakıt kaydı tipi: istasyondan araca, depoya alım, depodan araca
const String fuelStation = 'İstasyondan araca';
const String fuelTankIn = 'Depoya alım';
const String fuelTankOut = 'Depodan araca';
const List<String> fuelKinds = [fuelStation, fuelTankIn, fuelTankOut];

/// Yakıt kaydının tutarı
double fuelAmount(Rec r) {
  final t = r.n('tutar');
  if (t > 0) return t;
  return r.n('litre') * r.n('fiyat');
}

/// Gider olarak sayılan yakıt (depodan araca verilen ayrıca gider sayılmaz → mükerrer olmaz)
bool fuelIsExpense(Rec r) => r.s('kayit_turu') != fuelTankOut;

/// Tüketim olarak sayılan yakıt (depoya alım tüketim değildir)
bool fuelIsConsumption(Rec r) => r.s('kayit_turu') != fuelTankIn;

double maintAmount(Rec r) => r.n('parca_tutar') + r.n('iscilik') + r.n('servis');

/// Bir işin KDV dahil toplam bedeli
double jobGross(Rec job) => job.n('anlasilan_fiyat') * (1 + job.n('kdv_orani') / 100);

/// Bir işe ait tahsilatlar (kasa gelirlerinde is_id eşleşenler)
double jobReceived(Rec job, List<Rec> kasa) {
  var sum = 0.0;
  for (final k in kasa) {
    if (k.s('yon') == 'gelir' && k.s('is_id') == job.id.toString()) sum += k.n('tutar');
  }
  return sum;
}

double jobRemaining(Rec job, List<Rec> kasa) {
  final r = jobGross(job) - jobReceived(job, kasa);
  return r < 0.005 && r > -0.005 ? 0 : r;
}

/// İşin net kârı (KDV hariç): anlaşılan fiyat − gerçekleşen maliyet
double jobProfit(Rec job) => job.n('anlasilan_fiyat') - job.n('gerceklesen_maliyet');

bool jobCompleted(Rec job) => job.s('durum') == 'Tamamlandı';

class FinanceSummary {
  double income = 0; // nakit gelir (tahsilat dahil)
  double expense = 0; // tüm nakit çıkışları
  double operatingExpense = 0; // gider niteliğindeki çıkışlar
  final Map<String, double> incomeByCat = {};
  final Map<String, double> expenseByCat = {};
  final Map<String, double> inByMethod = {};
  final Map<String, double> outByMethod = {};

  double get net => income - expense;
  double get operatingNet => income - operatingExpense;

  void addIn(String cat, String method, double v) {
    income += v;
    incomeByCat[cat] = (incomeByCat[cat] ?? 0) + v;
    inByMethod[method] = (inByMethod[method] ?? 0) + v;
  }

  void addOut(String cat, String method, double v) {
    expense += v;
    if (!nonExpenseCategories.contains(cat)) operatingExpense += v;
    expenseByCat[cat] = (expenseByCat[cat] ?? 0) + v;
    outByMethod[method] = (outByMethod[method] ?? 0) + v;
  }
}

String _method(Rec r) {
  final m = r.s('odeme_yontemi');
  return m.isEmpty ? 'Nakit' : m;
}

/// Gelir-gider (nakit esaslı) özeti. Yakıt, bakım ve personel ödemeleri kendi
/// modüllerinden; diğerleri kasa hareketlerinden gelir. Aynı gider iki modüle
/// girilmemelidir (kasa'da "Mazot" kategorisi yalnızca yakıt modülü dışı alımlar içindir).
FinanceSummary cashSummary({
  required Period p,
  required List<Rec> kasa,
  required List<Rec> fuel,
  required List<Rec> maint,
  required List<Rec> staffPayments,
}) {
  final s = FinanceSummary();
  for (final k in kasa) {
    if (!p.contains(k.date)) continue;
    final cat = k.s('kategori').isEmpty ? (k.s('yon') == 'gelir' ? 'Diğer gelir' : 'Diğer gider') : k.s('kategori');
    if (k.s('yon') == 'gelir') {
      s.addIn(cat, _method(k), k.n('tutar'));
    } else {
      s.addOut(cat, _method(k), k.n('tutar'));
    }
  }
  for (final f in fuel) {
    if (!p.contains(f.date) || !fuelIsExpense(f)) continue;
    s.addOut('Mazot', _method(f), fuelAmount(f));
  }
  for (final m in maint) {
    if (!p.contains(m.date)) continue;
    final v = maintAmount(m);
    if (v > 0) s.addOut(m.s('tur') == 'Arıza / tamir' ? 'Tamir' : 'Bakım', _method(m), v);
  }
  for (final o in staffPayments) {
    if (!p.contains(o.date)) continue;
    s.addOut('Personel', _method(o), o.n('tutar'));
  }
  return s;
}

/// Kâr-zarar (tahakkuk esaslı) sonucu
class ProfitLoss {
  double jobRevenue = 0; // tamamlanan işlerin KDV hariç bedeli
  double otherRevenue = 0;
  final Map<String, double> expenses = {};
  double depreciation = 0;

  double get revenue => jobRevenue + otherRevenue;
  double get totalExpense => expenses.values.fold(0.0, (a, b) => a + b) + depreciation;
  double get profit => revenue - totalExpense;
}

/// Kâr-zarar: Gelir = dönemde tamamlanan işlerin anlaşılan bedeli (KDV hariç) +
/// iş tahsilatı dışındaki diğer gelirler. KDV, kredi anapara ve yatırım harcamaları gider değildir.
/// Amortisman isteğe bağlı eklenir (makine alım bedeli ayrıca gider yazılmaz).
ProfitLoss profitLoss({
  required Period p,
  required List<Rec> jobs,
  required List<Rec> kasa,
  required List<Rec> fuel,
  required List<Rec> maint,
  required List<Rec> staffPayments,
  double monthlyDepreciation = 0,
  double vatRateForIncome = 0,
}) {
  final pl = ProfitLoss();
  for (final j in jobs) {
    if (!jobCompleted(j)) continue;
    final d = j.d('bitis') ?? j.d('baslangic') ?? j.created;
    if (p.contains(d)) pl.jobRevenue += j.n('anlasilan_fiyat');
  }
  final cash = cashSummary(p: p, kasa: kasa, fuel: fuel, maint: maint, staffPayments: staffPayments);
  cash.incomeByCat.forEach((cat, v) {
    if (cat != 'İş tahsilatı') {
      // Diğer gelirler KDV dahil girilmişse KDV ayrıştırılır
      pl.otherRevenue += vatRateForIncome > 0 ? v / (1 + vatRateForIncome / 100) : v;
    }
  });
  cash.expenseByCat.forEach((cat, v) {
    if (!nonExpenseCategories.contains(cat)) pl.expenses[cat] = v;
  });
  if (monthlyDepreciation > 0) {
    final months = p.months > 1200 ? 0.0 : p.months;
    pl.depreciation = monthlyDepreciation * months;
  }
  return pl;
}

/// Alacak / borç özeti
class DebtSummary {
  double jobReceivables = 0;
  double otherReceivables = 0;
  double debts = 0;
  double staffDue = 0;
  double get totalReceivables => jobReceivables + otherReceivables;
  double get totalDebts => debts + staffDue;
  double get net => totalReceivables - totalDebts;
}

double abRemaining(Rec r) {
  if (r.b('odendi')) return 0;
  final rem = r.n('tutar') - r.n('odenen');
  return rem > 0 ? rem : 0;
}

/// Personelin belirli dönem (yyyy-aa) için hak edişi ve ödemeleri
class StaffMonth {
  final double due; // maaş + fazla mesai + prim (net ödenecek)
  final double paid; // maaş/prim/mesai ödemeleri
  final double advance; // avanslar
  const StaffMonth(this.due, this.paid, this.advance);
  double get remaining {
    final r = due - paid - advance;
    return r > 0 ? r : 0;
  }
}

String periodKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

StaffMonth staffMonth(Rec staff, List<Rec> payments, String period) {
  final due = staff.n('maas') + staff.n('fazla_mesai') + staff.n('prim');
  var paid = 0.0, adv = 0.0;
  for (final p in payments) {
    if (p.s('personel_id') != staff.id.toString()) continue;
    final per = p.s('donem').isNotEmpty ? p.s('donem') : periodKey(p.date);
    if (per != period) continue;
    if (p.s('odeme_turu') == 'Avans') {
      adv += p.n('tutar');
    } else {
      paid += p.n('tutar');
    }
  }
  return StaffMonth(due, paid, adv);
}

/// Personelin toplam aylık işveren maliyeti
double staffEmployerCost(Rec s) =>
    s.n('maas') + s.n('sgk') + s.n('yemek') + s.n('yol') + s.n('fazla_mesai') + s.n('prim');

double staffHourly(Rec s) => sdiv(staffEmployerCost(s), s.n('aylik_saat'));
double staffDaily(Rec s) => sdiv(staffEmployerCost(s), s.n('aylik_gun'));

DebtSummary debtSummary({
  required List<Rec> jobs,
  required List<Rec> kasa,
  required List<Rec> ab,
  required List<Rec> staff,
  required List<Rec> staffPayments,
  required DateTime now,
}) {
  final d = DebtSummary();
  for (final j in jobs) {
    final rem = jobRemaining(j, kasa);
    if (rem > 0) d.jobReceivables += rem;
  }
  for (final r in ab) {
    if (r.s('tur') == 'Alacak') {
      d.otherReceivables += abRemaining(r);
    } else {
      d.debts += abRemaining(r);
    }
  }
  final per = periodKey(now);
  for (final s in staff) {
    if (s.b('pasif')) continue;
    d.staffDue += staffMonth(s, staffPayments, per).remaining;
  }
  return d;
}

/// Kasa bakiyeleri (açılış + tüm hareketler)
Map<String, double> cashBalances({
  required double openingCash,
  required double openingBank,
  required FinanceSummary allTime,
}) {
  final cash = openingCash + (allTime.inByMethod['Nakit'] ?? 0) - (allTime.outByMethod['Nakit'] ?? 0);
  final bank = openingBank + (allTime.inByMethod['Banka'] ?? 0) - (allTime.outByMethod['Banka'] ?? 0);
  final card = (allTime.outByMethod['Kredi kartı'] ?? 0) - (allTime.inByMethod['Kredi kartı'] ?? 0);
  return {'Nakit': cash, 'Banka': bank, 'Kredi kartı harcaması': card, 'Toplam (nakit + banka)': cash + bank};
}

/// Yakıt analizi: araç bazında tüketim
class FuelStats {
  double liters = 0;
  double amount = 0;
  double trips = 0;
  double? firstHour, lastHour, firstKm, lastKm;
  double lastLiters = 0; // ilk kayıttaki litre (aralık dışı)
  int count = 0;

  double get hoursSpan => (firstHour != null && lastHour != null) ? lastHour! - firstHour! : 0;
  double get kmSpan => (firstKm != null && lastKm != null) ? lastKm! - firstKm! : 0;

  /// Sayaç aralığında tüketilen litre (ilk dolum hariç: tam depo yöntemi)
  double get spanLiters => liters - lastLiters;
  double get perHour => sdiv(spanLiters, hoursSpan);
  double get per100Km => sdiv(spanLiters, kmSpan) * 100;
  double get perTrip => sdiv(liters, trips);
  double get avgPrice => sdiv(amount, liters);
}

Map<String, FuelStats> fuelStatsByVehicle(List<Rec> fuel, Period p) {
  final res = <String, FuelStats>{};
  final sorted = fuel.where((f) => fuelIsConsumption(f) && p.contains(f.date)).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  for (final f in sorted) {
    final id = f.s('makine_id');
    if (id.isEmpty) continue;
    final st = res.putIfAbsent(id, () => FuelStats());
    st.count++;
    st.liters += f.n('litre');
    st.amount += fuelAmount(f);
    st.trips += f.n('sefer');
    final h = f.n('sayac_saat');
    final km = f.n('sayac_km');
    if (h > 0) {
      if (st.firstHour == null) {
        st.firstHour = h;
        if (st.count == 1) st.lastLiters = f.n('litre');
      }
      st.lastHour = h;
    }
    if (km > 0) {
      if (st.firstKm == null) {
        st.firstKm = km;
        if (st.count == 1 && h <= 0) st.lastLiters = f.n('litre');
      }
      st.lastKm = km;
    }
  }
  return res;
}
