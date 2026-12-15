import 'package:flutter/material.dart';

import '../../core/calc/finance.dart';
import '../../core/db.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/settings.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import 'records.dart';

class FuelScreen extends StatelessWidget {
  const FuelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Yakıt'),
          bottom: const TabBar(isScrollable: true, tabs: [
            Tab(text: 'Hesaplama'),
            Tab(text: 'Kayıtlar'),
            Tab(text: 'Araç bazında'),
            Tab(text: 'Depo'),
            Tab(text: 'Fiyat geçmişi'),
          ]),
        ),
        floatingActionButton: Builder(builder: (ctx) {
          return FloatingActionButton.extended(
            onPressed: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => RecordFormScreen(fuelDef))),
            icon: const Icon(Icons.add),
            label: const Text('Yakıt kaydı'),
          );
        }),
        body: const TabBarView(children: [_FuelCalc(), _FuelList(), _FuelByVehicle(), _TankTab(), _PriceHistory()]),
      ),
    );
  }
}

class _FuelCalc extends StatefulWidget {
  const _FuelCalc();
  @override
  State<_FuelCalc> createState() => _FuelCalcState();
}

class _FuelCalcState extends State<_FuelCalc> {
  final price = TextEditingController();
  final lph = TextEditingController();
  final hours = TextEditingController();
  final l100 = TextEditingController();
  final km = TextEditingController();
  final trips = TextEditingController();
  final kmPerTrip = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (S.fuelPrice > 0) price.text = rawNum(S.fuelPrice);
  }

  double _v(TextEditingController c) => parseNum(c.text) ?? 0;

  @override
  Widget build(BuildContext context) {
    final p = _v(price);
    final h = _v(lph) * p;
    final k = _v(l100) / 100 * p;
    return ListView(children: [
      Section('Mazot litre fiyatı', [
        NumInput('Litre fiyatı', price, suffix: 'TL', onChanged: () => setState(() {})),
        Text('Genel kayıtlı fiyat: ${S.fuelPrice > 0 ? fmtTL(S.fuelPrice) : 'girilmemiş'} (Fiyat geçmişi sekmesinden değiştirilir)',
            style: const TextStyle(fontSize: 12)),
      ], icon: Icons.local_gas_station),
      Section('Saatlik yakıt (iş makineleri)', [
        NumInput('Saatlik tüketim', lph, suffix: 'L/saat', onChanged: () => setState(() {})),
        NumInput('Çalışma süresi', hours, suffix: 'saat', onChanged: () => setState(() {})),
        ResultRow('Saatlik yakıt maliyeti', fmtTL(h), big: true),
        if (_v(hours) > 0) ResultRow('${fmtNum(_v(hours))} saat için', '${fmtNum(_v(lph) * _v(hours))} L · ${fmtTL(h * _v(hours))}'),
      ], icon: Icons.timer),
      Section('Kilometre yakıt (kamyon)', [
        NumInput('100 km tüketim', l100, suffix: 'L/100 km', onChanged: () => setState(() {})),
        NumInput('Mesafe', km, suffix: 'km', onChanged: () => setState(() {})),
        ResultRow('Kilometre yakıt maliyeti', fmtTL(k), big: true, note: '100 km tüketim ÷ 100 × mazot fiyatı'),
        if (_v(km) > 0) ResultRow('${fmtNum(_v(km))} km için', '${fmtNum(_v(l100) / 100 * _v(km))} L · ${fmtTL(k * _v(km))}'),
      ], icon: Icons.route),
      Section('Sefer başına yakıt', [
        NumInput('Sefer başına mesafe (gidiş+dönüş)', kmPerTrip, suffix: 'km', onChanged: () => setState(() {})),
        NumInput('Sefer sayısı', trips, onChanged: () => setState(() {})),
        ResultRow('Sefer başına yakıt', '${fmtNum(_v(l100) / 100 * _v(kmPerTrip))} L · ${fmtTL(k * _v(kmPerTrip))}', big: true),
        if (_v(trips) > 0) ResultRow('Toplam', '${fmtNum(_v(l100) / 100 * _v(kmPerTrip) * _v(trips))} L · ${fmtTL(k * _v(kmPerTrip) * _v(trips))}'),
        const Text('100 km tüketim alanı yukarıdaki bölümle ortaktır.', style: TextStyle(fontSize: 11)),
      ], icon: Icons.local_shipping),
      const SizedBox(height: 80),
    ]);
  }
}

class _FuelList extends StatelessWidget {
  const _FuelList();
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Db.I.changes,
      builder: (_, __, ___) {
        final l = Db.I.list(T.yakit).toList()..sort(fuelDef.sort!);
        final now = DateTime.now();
        double sumL(Period p) => l.where((f) => p.contains(f.date) && fuelIsConsumption(f)).fold(0.0, (a, f) => a + f.n('litre'));
        double sumTL(Period p) => l.where((f) => p.contains(f.date) && fuelIsExpense(f)).fold(0.0, (a, f) => a + fuelAmount(f));
        return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
          Section('Toplam yakıt', [
            ResultRow('Bugün', '${fmtNum(sumL(Period.day(now)))} L · ${fmtTL(sumTL(Period.day(now)))}'),
            ResultRow('Bu ay', '${fmtNum(sumL(Period.month(now)))} L · ${fmtTL(sumTL(Period.month(now)))}', big: true),
            ResultRow('Bu yıl', '${fmtNum(sumL(Period.year(now)))} L · ${fmtTL(sumTL(Period.year(now)))}'),
          ], icon: Icons.local_gas_station),
          if (l.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('Yakıt kaydı yok.'))),
          for (final r in l)
            Card(
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: ListTile(
                leading: const Icon(Icons.local_gas_station),
                title: Text(fuelDef.titleOf(r), style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(fuelDef.subtitleOf!(r)),
                trailing: Text(fmtTL(fuelAmount(r)), style: const TextStyle(fontWeight: FontWeight.bold)),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecordDetailScreen(fuelDef, r))),
              ),
            ),
        ]);
      },
    );
  }
}

class _FuelByVehicle extends StatefulWidget {
  const _FuelByVehicle();
  @override
  State<_FuelByVehicle> createState() => _FuelByVehicleState();
}

class _FuelByVehicleState extends State<_FuelByVehicle> {
  String range = 'ay';

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final p = range == 'ay' ? Period.month(now) : (range == 'yil' ? Period.year(now) : Period.all());
    return ValueListenableBuilder<int>(
      valueListenable: Db.I.changes,
      builder: (_, __, ___) {
        final stats = fuelStatsByVehicle(Db.I.list(T.yakit), p);
        return ListView(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'ay', label: Text('Bu ay')),
                ButtonSegment(value: 'yil', label: Text('Bu yıl')),
                ButtonSegment(value: 'hepsi', label: Text('Tümü')),
              ],
              selected: {range},
              onSelectionChanged: (s) => setState(() => range = s.first),
            ),
          ),
          if (stats.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('Bu dönemde araca verilmiş yakıt kaydı yok.'))),
          for (final e in stats.entries)
            Section(refName(e.key), [
              ResultRow('Toplam yakıt', '${fmtNum(e.value.liters)} L'),
              ResultRow('Toplam gider', fmtTL(e.value.amount)),
              ResultRow('Ortalama litre fiyatı', fmtTL(e.value.avgPrice)),
              if (e.value.hoursSpan > 0) ResultRow('Saatlik tüketim', '${fmtNum(e.value.perHour)} L/saat', note: '${fmtNum(e.value.hoursSpan)} saatlik sayaç aralığı'),
              if (e.value.kmSpan > 0) ResultRow('100 km tüketimi', '${fmtNum(e.value.per100Km)} L/100 km', note: '${fmtNum(e.value.kmSpan, decimals: 0)} km sayaç aralığı'),
              if (e.value.trips > 0) ResultRow('Sefer başına tüketim', '${fmtNum(e.value.perTrip)} L'),
              if (e.value.hoursSpan <= 0 && e.value.kmSpan <= 0)
                const Text('Saatlik/km tüketim için en az iki kayıtta sayaç (saat/km) girilmelidir.', style: TextStyle(fontSize: 11)),
            ], icon: Icons.agriculture),
        ]);
      },
    );
  }
}

class _TankTab extends StatelessWidget {
  const _TankTab();
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Db.I.changes,
      builder: (_, __, ___) {
        final fuel = Db.I.list(T.yakit);
        final inL = fuel.where((f) => f.s('kayit_turu') == fuelTankIn).fold(0.0, (a, f) => a + f.n('litre'));
        final inTL = fuel.where((f) => f.s('kayit_turu') == fuelTankIn).fold(0.0, (a, f) => a + fuelAmount(f));
        final outL = fuel.where((f) => f.s('kayit_turu') == fuelTankOut).fold(0.0, (a, f) => a + f.n('litre'));
        final open = S.n('depo_acilis_litre');
        final bal = open + inL - outL;
        final avg = inL > 0 ? inTL / inL : 0.0;
        return ListView(children: [
          Section('Depo yakıt durumu', [
            ResultRow('Açılış stoku', '${fmtNum(open)} L'),
            ResultRow('Depoya alınan', '${fmtNum(inL)} L', note: fmtTL(inTL)),
            ResultRow('Depodan araçlara verilen', '${fmtNum(outL)} L'),
            const Divider(),
            ResultRow('Depoda kalan (hesaplanan)', '${fmtNum(bal)} L', big: true, color: bal < 0 ? lossColor : null),
            ResultRow('Depoya alım ort. fiyatı', fmtTL(avg)),
            ResultRow('Kalan stok değeri', fmtTL(bal > 0 ? bal * avg : 0)),
            if (bal < 0) const Text('Depodan verilen miktar, alınan miktardan fazla görünüyor. Kayıtları veya açılış stokunu kontrol edin.', style: TextStyle(color: Colors.red, fontSize: 12)),
          ], icon: Icons.propane_tank),
          Padding(
            padding: const EdgeInsets.all(12),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.edit),
              label: const Text('Açılış stokunu ayarla'),
              onPressed: () async {
                final c = TextEditingController(text: rawNum(open));
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Depo açılış stoku (litre)'),
                    content: NumInput('Litre', c),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet')),
                    ],
                  ),
                );
                if (ok == true) await S.put('depo_acilis_litre', (parseNum(c.text) ?? 0).toString());
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Text(
                'Depoya alım gider olarak yazılır; depodan araca verilen yakıt ikinci kez gider sayılmaz, yalnızca araç tüketimine işlenir.',
                style: TextStyle(fontSize: 12)),
          ),
        ]);
      },
    );
  }
}

class _PriceHistory extends StatelessWidget {
  const _PriceHistory();
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Db.I.changes,
      builder: (_, __, ___) {
        final l = Db.I.list(T.mazotFiyat).toList().reversed.toList();
        return ListView(children: [
          Section('Güncel mazot fiyatı', [
            ResultRow('Litre fiyatı', S.fuelPrice > 0 ? fmtTL(S.fuelPrice) : 'Girilmemiş', big: true),
            const Gap(6),
            FilledButton.icon(
              onPressed: () async {
                final c = TextEditingController(text: rawNum(S.fuelPrice));
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Yeni mazot litre fiyatı'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      NumInput('Litre fiyatı', c, suffix: 'TL'),
                      const Text('Yeni maliyet hesaplamaları bu fiyatla güncellenir. "Bugünkü fiyatlarla kaydet" ile saklanmış eski hesaplar değişmez.', style: TextStyle(fontSize: 12)),
                    ]),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet')),
                    ],
                  ),
                );
                if (ok == true) {
                  final v = parseNum(c.text);
                  if (v == null || v <= 0) {
                    if (context.mounted) snack(context, 'Geçerli bir fiyat girin.');
                  } else {
                    await S.setFuelPrice(v);
                  }
                }
              },
              icon: const Icon(Icons.edit),
              label: const Text('Fiyatı değiştir'),
            ),
          ], icon: Icons.price_change),
          Section('Geçmiş fiyatlar', [
            if (l.isEmpty) const Text('Henüz fiyat değişikliği yok.'),
            for (final r in l)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(fmtTL(r.n('fiyat')), style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(fmtDateTime(DateTime.tryParse(r.s('tarih')))),
                trailing: Text(r.n('eski_fiyat') > 0 ? 'önceki ${fmtTL(r.n('eski_fiyat'))}' : ''),
              ),
          ], icon: Icons.history),
        ]);
      },
    );
  }
}
