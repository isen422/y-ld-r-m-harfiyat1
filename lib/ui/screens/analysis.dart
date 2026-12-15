import 'package:flutter/material.dart';

import '../../core/calc/calc_util.dart';
import '../../core/calc/finance.dart';
import '../../core/calc/machine_cost.dart';
import '../../core/calc/pricing.dart';
import '../../core/calc/scenarios.dart';
import '../../core/calc/truck_cost.dart';
import '../../core/db.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/settings.dart';
import '../../core/summary.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';

class _MachinePick extends StatelessWidget {
  final String label;
  final bool truck;
  final String? value;
  final ValueChanged<String?> onChanged;
  const _MachinePick(this.label, this.truck, this.value, this.onChanged);

  @override
  Widget build(BuildContext context) {
    final l = Db.I.list(T.makine).where((m) => isTruckType(m.s('tur')) == truck).toList();
    final cur = l.any((m) => m.id.toString() == value) ? value : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DropdownButtonFormField<String>(
        value: cur,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, helperText: l.isEmpty ? 'Önce profil ekleyin.' : null),
        items: [for (final m in l) DropdownMenuItem(value: m.id.toString(), child: Text(machineName(m), overflow: TextOverflow.ellipsis))],
        onChanged: onChanged,
      ),
    );
  }
}

class AnalysisScreen extends StatelessWidget {
  const AnalysisScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Analiz ve karşılaştırma'),
          bottom: const TabBar(isScrollable: true, tabs: [
            Tab(text: 'Makine senaryosu'),
            Tab(text: 'Kamyon senaryosu'),
            Tab(text: 'Kirala / satın al'),
            Tab(text: 'Makine karşılaştır'),
            Tab(text: 'Başabaş'),
            Tab(text: 'Kârlılık'),
          ]),
        ),
        body: const TabBarView(children: [_MachineScen(), _TruckScen(), _RentBuy(), _Compare(), _BreakEven(), _Profitability()]),
      ),
    );
  }
}

Widget _scenarioTable(List<ScenarioRow> rows) {
  return DataTable2(['Kalem', 'Mevcut', 'Senaryo', 'Fark'], [
    for (final r in rows)
      [r.label, fmtNum(r.base), fmtNum(r.scenario), '${r.diff >= 0 ? '+' : ''}${fmtNum(r.diff)} (${fmtPct(r.diffPct, decimals: 1)})']
  ]);
}

class _MachineScen extends StatefulWidget {
  const _MachineScen();
  @override
  State<_MachineScen> createState() => _MachineScenState();
}

class _MachineScenState extends State<_MachineScen> {
  String? id;
  final fuel = TextEditingController(text: '10');
  final hours = TextEditingController(text: '-20');
  final sal = TextEditingController(text: '0');

  double _v(TextEditingController c) => parseNum(c.text) ?? 0;

  @override
  Widget build(BuildContext context) {
    final m = Db.I.byIdStr(id);
    return ListView(children: [
      Section('Senaryo', [
        _MachinePick('İş makinesi profili', false, id, (v) => setState(() => id = v)),
        const Text('Değişim oranları (eksi değer = azalma):', style: TextStyle(fontSize: 12)),
        const Gap(6),
        Row(children: [
          Expanded(child: NumInput('Mazot fiyatı', fuel, suffix: '%', onChanged: () => setState(() {}))),
          const SizedBox(width: 8),
          Expanded(child: NumInput('Aylık saat', hours, suffix: '%', onChanged: () => setState(() {}))),
        ]),
        NumInput('Personel maaşı', sal, suffix: '%', onChanged: () => setState(() {})),
      ], icon: Icons.tune),
      if (m != null)
        Section('Sonuç', [
          _scenarioTable(runMachineScenario(m.data, MachineScenario(fuelChangePct: _v(fuel), hoursChangePct: _v(hours), salaryChangePct: _v(sal)), globalFuelPrice: S.fuelPrice)),
          const Gap(8),
          const Text('Saatlik maliyet: mazot artışı yakıt kalemini, çalışma saatinin azalması sabit giderlerin saat payını büyütür.', style: TextStyle(fontSize: 11)),
        ], icon: Icons.compare_arrows)
      else
        const Padding(padding: EdgeInsets.all(24), child: Text('Bir makine profili seçin.')),
    ]);
  }
}

class _TruckScen extends StatefulWidget {
  const _TruckScen();
  @override
  State<_TruckScen> createState() => _TruckScenState();
}

class _TruckScenState extends State<_TruckScen> {
  String? id;
  final fuel = TextEditingController(text: '10');
  final trips = TextEditingController(text: '20');
  final sal = TextEditingController(text: '0');
  double _v(TextEditingController c) => parseNum(c.text) ?? 0;

  @override
  Widget build(BuildContext context) {
    final m = Db.I.byIdStr(id);
    return ListView(children: [
      Section('Senaryo', [
        _MachinePick('Kamyon profili', true, id, (v) => setState(() => id = v)),
        Row(children: [
          Expanded(child: NumInput('Mazot fiyatı', fuel, suffix: '%', onChanged: () => setState(() {}))),
          const SizedBox(width: 8),
          Expanded(child: NumInput('Sefer sayısı', trips, suffix: '%', onChanged: () => setState(() {}))),
        ]),
        NumInput('Şoför maaşı', sal, suffix: '%', onChanged: () => setState(() {})),
      ], icon: Icons.tune),
      if (m != null)
        Section('Sonuç', [
          _scenarioTable(runTruckScenario(m.data, fuelChangePct: _v(fuel), tripsChangePct: _v(trips), salaryChangePct: _v(sal), globalFuelPrice: S.fuelPrice)),
          const Gap(8),
          const Text('Sefer artışında aylık km ve çalışma saati de orantılı artar kabul edilir; sabit giderler sefer başına düşer.', style: TextStyle(fontSize: 11)),
        ], icon: Icons.compare_arrows)
      else
        const Padding(padding: EdgeInsets.all(24), child: Text('Bir kamyon profili seçin.')),
    ]);
  }
}

class _RentBuy extends StatefulWidget {
  const _RentBuy();
  @override
  State<_RentBuy> createState() => _RentBuyState();
}

class _RentBuyState extends State<_RentBuy> {
  String? id;
  final hours = TextEditingController();
  final rent = TextEditingController();
  final fixedRent = TextEditingController();
  bool fuelInc = false;
  bool opInc = false;
  double _v(TextEditingController c) => parseNum(c.text) ?? 0;

  @override
  Widget build(BuildContext context) {
    final m = Db.I.byIdStr(id);
    MachineResult? own;
    RentVsBuyResult? r;
    if (m != null) {
      own = calcMachine(m.data, globalFuelPrice: S.fuelPrice);
      if (hours.text.isEmpty) hours.text = rawNum(own.monthlyHours);
      if (_v(rent) > 0 || _v(fixedRent) > 0) {
        r = rentVsBuy(own: own, hours: _v(hours), rentPerHour: _v(rent), rentIncludesFuel: fuelInc, rentIncludesOperator: opInc, rentFixedMonthly: _v(fixedRent));
      }
    }
    return ListView(children: [
      Section('Kiralama mı, satın alma mı?', [
        _MachinePick('Sahip olunan / alınacak makine profili', false, id, (v) => setState(() {
              id = v;
              hours.clear();
            })),
        NumInput('Aylık çalışma saati', hours, suffix: 'saat', onChanged: () => setState(() {})),
        NumInput('Kira bedeli (saatlik)', rent, suffix: 'TL/saat', onChanged: () => setState(() {})),
        NumInput('Sabit aylık kira (varsa)', fixedRent, suffix: 'TL', onChanged: () => setState(() {})),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Kira bedeline yakıt dahil'), value: fuelInc, onChanged: (v) => setState(() => fuelInc = v)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Kira bedeline operatör dahil'), value: opInc, onChanged: (v) => setState(() => opInc = v)),
      ], icon: Icons.balance),
      if (r != null)
        Section('Sonuç', [
          ResultRow('Satın alma / sahip olma (aylık)', fmtTL(r.ownMonthly)),
          ResultRow('Kiralama (aylık)', fmtTL(r.rentMonthly)),
          const Divider(),
          ResultRow(r.buyIsBetter ? 'SATIN ALMAK / SAHİP OLMAK AVANTAJLI' : 'KİRALAMAK AVANTAJLI', '${fmtTL(r.difference)} / ay', big: true, color: profitColor),
          if (r.indifferenceHours != null) ResultRow('Eşitlik noktası', '${fmtNum(r.indifferenceHours)} saat/ay', note: 'Bu saatin üstünde ve altında tercih değişir'),
          const Text('Sahip olma maliyeti makinenin sabit giderlerini (amortisman, sigorta, faiz, personel vb.) içerir.', style: TextStyle(fontSize: 11)),
        ], icon: Icons.analytics)
      else
        const Padding(padding: EdgeInsets.all(24), child: Text('Profil seçip kira bedelini girin.')),
    ]);
  }
}

class _Compare extends StatefulWidget {
  const _Compare();
  @override
  State<_Compare> createState() => _CompareState();
}

class _CompareState extends State<_Compare> {
  String? a, b;
  final hours = TextEditingController(text: '100');

  @override
  Widget build(BuildContext context) {
    final ma = Db.I.byIdStr(a), mb = Db.I.byIdStr(b);
    final h = parseNum(hours.text) ?? 0;
    final fp = S.fuelPrice;
    final ca = ma == null ? null : calcMachine(ma.data, globalFuelPrice: fp);
    final cb = mb == null ? null : calcMachine(mb.data, globalFuelPrice: fp);
    return ListView(children: [
      Section('Yeni makine alınırsa maliyet ne olur?', [
        const Text('Mevcut makine ile yeni (aday) makine profilini karşılaştırın. Aday için önce profil oluşturun.', style: TextStyle(fontSize: 12)),
        const Gap(8),
        _MachinePick('Mevcut makine', false, a, (v) => setState(() => a = v)),
        _MachinePick('Yeni / aday makine', false, b, (v) => setState(() => b = v)),
        NumInput('Aylık çalışma saati (her ikisi için)', hours, suffix: 'saat', onChanged: () => setState(() {})),
      ], icon: Icons.compare),
      if (ca != null && cb != null && h > 0)
        Section('Karşılaştırma ($h saat/ay)', [
          DataTable2(['', 'Mevcut', 'Yeni'], [
            ['Saatlik yakıt', fmtNum(ca.fuelPerHour), fmtNum(cb.fuelPerHour)],
            ['Saatlik değişken', fmtNum(ca.variablePerHour), fmtNum(cb.variablePerHour)],
            ['Aylık sabit', fmtNum(ca.fixedMonthly), fmtNum(cb.fixedMonthly)],
            ['Aylık toplam', fmtNum(ca.fixedMonthly + ca.variablePerHour * h), fmtNum(cb.fixedMonthly + cb.variablePerHour * h)],
            ['Saatlik toplam', fmtNum(sdiv(ca.fixedMonthly, h) + ca.variablePerHour), fmtNum(sdiv(cb.fixedMonthly, h) + cb.variablePerHour)],
          ]),
          const Gap(8),
          Builder(builder: (_) {
            final ha = sdiv(ca.fixedMonthly, h) + ca.variablePerHour;
            final hb = sdiv(cb.fixedMonthly, h) + cb.variablePerHour;
            final d = hb - ha;
            return ResultRow(d <= 0 ? 'Yeni makine saatte daha ucuz' : 'Yeni makine saatte daha pahalı', '${fmtTL(d.abs())}/saat',
                big: true, color: d <= 0 ? profitColor : lossColor);
          }),
        ], icon: Icons.analytics)
      else
        const Padding(padding: EdgeInsets.all(24), child: Text('İki profil seçin.')),
    ]);
  }
}

class _BreakEven extends StatefulWidget {
  const _BreakEven();
  @override
  State<_BreakEven> createState() => _BreakEvenState();
}

class _BreakEvenState extends State<_BreakEven> {
  String? mid, tid;
  final mPrice = TextEditingController();
  final tPrice = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final fp = S.fuelPrice;
    final m = Db.I.byIdStr(mid);
    final t = Db.I.byIdStr(tid);
    final mc = m == null ? null : calcMachine(m.data, globalFuelPrice: fp);
    final tc = t == null ? null : calcTruck(t.data, globalFuelPrice: fp);
    return ListView(children: [
      Section('Bir ayda kaç saat çalışırsam masraflarımı karşılarım?', [
        _MachinePick('İş makinesi profili', false, mid, (v) => setState(() {
              mid = v;
              mPrice.clear();
            })),
        if (mc != null) ...[
          NumInput('Satış fiyatınız (KDV hariç, saatlik)', mPrice, suffix: 'TL/saat', onChanged: () => setState(() {})),
          Text('Boş bırakırsanız maliyet + varsayılan kâr (%${fmtNum(S.profitRate, decimals: 0)}) kullanılır.', style: const TextStyle(fontSize: 11)),
          Builder(builder: (_) {
            final price = parseNum(mPrice.text) ?? (priceFromCost(mc.totalPerHour, S.profitRate, S.profitMode) ?? mc.totalPerHour);
            final be = breakEvenHours(mc.fixedMonthly, mc.variablePerHour, price);
            return Column(children: [
              ResultRow('Fiyat', fmtTL(price)),
              ResultRow('Aylık sabit gider', fmtTL(mc.fixedMonthly)),
              ResultRow('Saatlik değişken gider', fmtTL(mc.variablePerHour)),
              ResultRow('Saat başı katkı', fmtTL(price - mc.variablePerHour), color: pnColor(price - mc.variablePerHour)),
              const Divider(),
              if (be == null)
                const ResultRow('Başabaş', 'Fiyat değişken gideri karşılamıyor', color: lossColor)
              else ...[
                ResultRow('BAŞABAŞ ÇALIŞMA SÜRESİ', '${fmtNum(be)} saat/ay', big: true),
                ResultRow('Günlük (25 gün)', '${fmtNum(be / 25)} saat'),
                ResultRow('Mevcut aylık saatinize göre', mc.monthlyHours >= be ? 'Karşılıyor' : 'Karşılamıyor', color: pnColor(mc.monthlyHours - be)),
              ],
            ]);
          }),
        ],
      ], icon: Icons.timer),
      Section('Kaç sefer yaparsam başabaş noktasına ulaşırım?', [
        _MachinePick('Kamyon profili', true, tid, (v) => setState(() {
              tid = v;
              tPrice.clear();
            })),
        if (tc != null) ...[
          NumInput('Sefer başına satış fiyatı (KDV hariç)', tPrice, suffix: 'TL', onChanged: () => setState(() {})),
          Builder(builder: (_) {
            final trip = tc.trip;
            final varPerTrip = trip != null
                ? trip.fuelCost + trip.kmVariableCost + (trip.minutes / 60) * tc.maintPerHour
                : sdiv(tc.monthlyFuelCost + tc.variablePerKm * tc.monthlyKm + tc.maintPerHour * tc.monthlyHours, tc.monthlyTrips);
            final avgCost = trip?.total ?? tc.perTripAvg;
            final price = parseNum(tPrice.text) ?? (priceFromCost(avgCost, S.profitRate, S.profitMode) ?? avgCost);
            final be = breakEvenTrips(tc.fixedMonthly, varPerTrip, price);
            return Column(children: [
              ResultRow('Sefer fiyatı', fmtTL(price)),
              ResultRow('Sefer başı değişken gider', fmtTL(varPerTrip)),
              ResultRow('Aylık sabit gider', fmtTL(tc.fixedMonthly)),
              const Divider(),
              if (be == null)
                const ResultRow('Başabaş', 'Fiyat değişken gideri karşılamıyor', color: lossColor)
              else ...[
                ResultRow('BAŞABAŞ SEFER SAYISI', '${fmtNum(be, decimals: 1)} sefer/ay', big: true),
                ResultRow('Şu anki aylık sefer', fmtNum(tc.monthlyTrips, decimals: 0), color: pnColor(tc.monthlyTrips - be)),
              ],
            ]);
          }),
        ],
      ], icon: Icons.local_shipping),
    ]);
  }
}

class _Profitability extends StatelessWidget {
  const _Profitability();
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Db.I.changes,
      builder: (_, __, ___) {
        final byV = profitByVehicle();
        final jobs = Db.I.list(T.isKaydi).where((j) => j.n('anlasilan_fiyat') > 0 && j.s('durum') != 'İptal').toList();
        final vData = [for (final e in byV.entries) MapEntry(refName(e.key), e.value)]..sort((a, b) => b.value.compareTo(a.value));
        final jData = [for (final j in jobs) MapEntry(jobDef.titleOf(j), jobProfit(j))]..sort((a, b) => b.value.compareTo(a.value));
        return ListView(children: [
          Section('Hangi araç daha fazla kazandırıyor?', [
            BarChartH(vData),
            if (vData.isEmpty) const Text('Tamamlanan işlerde araç seçilmemiş.', style: TextStyle(fontSize: 12)),
            const Text('Tamamlanan işlerin net kârı, işte çalışan araçlara eşit bölünür.', style: TextStyle(fontSize: 11)),
          ], icon: Icons.agriculture),
          Section('Hangi iş daha kârlı?', [
            BarChartH(jData.take(15).toList()),
            if (jData.length > 15) Text('İlk 15 iş gösteriliyor (${jData.length} iş).', style: const TextStyle(fontSize: 11)),
            const Text('İş kârı = anlaşılan fiyat (KDV hariç) − gerçekleşen maliyet.', style: TextStyle(fontSize: 11)),
          ], icon: Icons.assignment),
          Section('Teorik ve gerçekleşen maliyet', [
            if (jobs.where((j) => j.n('teorik_maliyet') > 0 && j.n('gerceklesen_maliyet') > 0).isEmpty)
              const Text('Her iki maliyeti de girilmiş iş yok.', style: TextStyle(fontSize: 12)),
            for (final j in jobs.where((j) => j.n('teorik_maliyet') > 0 && j.n('gerceklesen_maliyet') > 0))
              ResultRow(jobDef.titleOf(j), '${fmtTL(j.n('teorik_maliyet'))} → ${fmtTL(j.n('gerceklesen_maliyet'))}',
                  color: pnColor(j.n('teorik_maliyet') - j.n('gerceklesen_maliyet'))),
          ], icon: Icons.rule),
        ]);
      },
    );
  }
}
