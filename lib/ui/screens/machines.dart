import 'package:flutter/material.dart';

import '../../core/calc/depreciation.dart';
import '../../core/calc/machine_cost.dart';
import '../../core/calc/truck_cost.dart';
import '../../core/db.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/machine_defs.dart';
import '../../core/models.dart';
import '../../core/settings.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import '../widgets/maint_editor.dart';
import '../widgets/pricing_panel.dart';

enum MachineKind { loader, truck, all }

/// Makine / araç profil listesi
class MachineListScreen extends StatelessWidget {
  final MachineKind kind;
  final String title;
  const MachineListScreen(this.kind, this.title, {super.key});

  bool _match(Rec r) {
    final truck = isTruckType(r.s('tur'));
    switch (kind) {
      case MachineKind.loader:
        return !truck;
      case MachineKind.truck:
        return truck;
      case MachineKind.all:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => MachineEditScreen(truck: kind == MachineKind.truck, askType: kind == MachineKind.all))),
        icon: const Icon(Icons.add),
        label: Text(kind == MachineKind.truck ? 'Yeni kamyon' : 'Yeni makine'),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: Db.I.changes,
        builder: (ctx, _, __) {
          final list = Db.I.list(T.makine).where(_match).toList();
          if (list.isEmpty) {
            return const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('Profil yok. Sağ alttaki düğmeyle ekleyin.')));
          }
          return ListView(padding: const EdgeInsets.only(bottom: 90, top: 6), children: [
            for (final r in list) _tile(context, r),
          ]);
        },
      ),
    );
  }

  Widget _tile(BuildContext context, Rec r) {
    final truck = isTruckType(r.s('tur'));
    String sub;
    final fp = S.fuelPrice;
    if (truck) {
      final c = calcTruck(r.data, globalFuelPrice: fp);
      sub = '${fmtTL(c.perKm)}/km · ${fmtTL(c.perHour)}/saat';
    } else {
      final c = calcMachine(r.data, globalFuelPrice: fp);
      sub = '${fmtTL(c.totalPerHour)}/saat';
    }
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: ListTile(
        leading: Icon(truck ? Icons.local_shipping : Icons.agriculture, size: 30),
        title: Text(machineName(r), style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${machineTypes[r.s('tur')] ?? ''}\n$sub'),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'dup') {
              await Db.I.duplicate(r);
              snack(context, 'Profil çoğaltıldı.');
            } else if (v == 'del') {
              if (await confirm(context, '"${machineName(r)}" profili ve ona bağlı bakım geçmişi silinsin mi?')) {
                final id = r.id.toString();
                for (final b in Db.I.list(T.bakim).where((b) => b.s('makine_id') == id).toList()) {
                  await Db.I.delete(b);
                }
                await Db.I.delete(r);
              }
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'dup', child: Text('Çoğalt')),
            PopupMenuItem(value: 'del', child: Text('Sil')),
          ],
        ),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MachineEditScreen(rec: r, truck: truck))),
      ),
    );
  }
}

/// Makine / kamyon profili düzenleme + anlık maliyet sonucu
class MachineEditScreen extends StatefulWidget {
  final Rec? rec;
  final bool truck;
  final bool askType;
  const MachineEditScreen({super.key, this.rec, this.truck = false, this.askType = false});

  @override
  State<MachineEditScreen> createState() => _MachineEditScreenState();
}

class _MachineEditScreenState extends State<MachineEditScreen> {
  late Map<String, dynamic> data;
  late bool truck;
  Rec? saved;

  @override
  void initState() {
    super.initState();
    truck = widget.truck;
    saved = widget.rec;
    data = widget.rec != null
        ? Map<String, dynamic>.from(Db.I.byId(widget.rec!.id)?.data ?? widget.rec!.data)
        : <String, dynamic>{};
    if (widget.rec == null && !data.containsKey('tur')) {
      data['tur'] = truck ? 'kamyon' : 'kazici_yukleyici';
    }
  }

  Future<bool> _save({bool quiet = false}) async {
    if (!hasValue(data['ad'])) {
      snack(context, 'Profil adı zorunludur.');
      return false;
    }
    final r = saved ?? Rec(type: T.makine);
    r.data = Map<String, dynamic>.from(data);
    await Db.I.save(r);
    saved = r;
    if (!quiet && mounted) snack(context, 'Profil kaydedildi.');
    return true;
  }

  Future<void> _snapshot() async {
    if (!await _save(quiet: true)) return;
    final fp = S.fuelPrice;
    final rec = Rec(type: T.maliyetKaydi);
    if (truck) {
      final c = calcTruck(data, globalFuelPrice: fp);
      rec.data = {
        'tarih': DateTime.now().toIso8601String(),
        'hesap': 'Kamyon',
        'makine_id': saved!.id.toString(),
        'ad': machineName(saved!),
        'mazot_fiyati': fp,
        'saatlik': c.perHour,
        'km': c.perKm,
        'sefer': c.perTripAvg,
        'aylik': c.monthly,
        'gunluk': c.daily,
        'uyari_sayisi': c.warnings.length,
      };
    } else {
      final c = calcMachine(data, globalFuelPrice: fp);
      rec.data = {
        'tarih': DateTime.now().toIso8601String(),
        'hesap': 'İş makinesi',
        'makine_id': saved!.id.toString(),
        'ad': machineName(saved!),
        'mazot_fiyati': fp,
        'saatlik': c.totalPerHour,
        'aylik': c.monthly,
        'yillik': c.yearly,
        'gunluk': c.daily,
        'uyari_sayisi': c.warnings.length,
      };
    }
    await Db.I.save(rec);
    if (mounted) snack(context, 'Hesap, bugünkü mazot fiyatıyla kaydedildi. Sonradan mazot fiyatı değişse de bu kayıt değişmez.');
  }

  @override
  Widget build(BuildContext context) {
    final fp = S.fuelPrice;
    return Scaffold(
      appBar: AppBar(
        title: Text(saved == null ? (truck ? 'Yeni kamyon' : 'Yeni makine') : machineName(saved!), overflow: TextOverflow.ellipsis),
        actions: [IconButton(icon: const Icon(Icons.save), onPressed: _save, tooltip: 'Kaydet')],
      ),
      body: ListView(children: [
        if (fp <= 0)
          const WarnBox(['Genel mazot fiyatı girilmemiş. Ayarlar > Mazot fiyatı bölümünden girin.']),
        if (widget.askType && saved == null)
          Section('Profil türü', [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('İş makinesi'), icon: Icon(Icons.agriculture)),
                ButtonSegment(value: true, label: Text('Kamyon / tır'), icon: Icon(Icons.local_shipping)),
              ],
              selected: {truck},
              onSelectionChanged: (s) => setState(() {
                truck = s.first;
                data['tur'] = truck ? 'kamyon' : 'kazici_yukleyici';
              }),
            )
          ]),
        Section('Profil bilgileri', [
          FormFields(truck ? truckFields : machineFields, data, () => setState(() {})),
        ], icon: truck ? Icons.local_shipping : Icons.agriculture),
        Section('Bakım kalemleri ve değişim periyotları', [
          MaintEditor(data, () => setState(() {}), truck: truck),
        ], icon: Icons.build),
        truck ? _TruckResult(data) : _MachineResult(data),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(children: [
            Expanded(child: FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('PROFİLİ KAYDET'))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 30),
          child: OutlinedButton.icon(
              onPressed: _snapshot, icon: const Icon(Icons.history), label: const Text('Bu hesabı bugünkü fiyatlarla kaydet')),
        ),
      ]),
    );
  }
}

class _MachineResult extends StatelessWidget {
  final Map<String, dynamic> data;
  const _MachineResult(this.data);

  @override
  Widget build(BuildContext context) {
    final fp = S.fuelPrice;
    final c = calcMachine(data, globalFuelPrice: fp);
    final dep = c.dep;
    return Column(children: [
      WarnBox(c.warnings),
      Section('Maliyet sonucu', [
        ResultRow('Dakikalık maliyet', fmtTL(c.perMinute)),
        ResultRow('Saatlik maliyet', fmtTL(c.totalPerHour), big: true),
        ResultRow('Günlük maliyet', fmtTL(c.daily), note: '${fmtNum(c.dailyHours)} saat/gün'),
        ResultRow('Aylık maliyet', fmtTL(c.monthly)),
        ResultRow('Yıllık maliyet', fmtTL(c.yearly)),
        const Divider(),
        ResultRow('Sadece yakıt maliyeti (saatlik)', fmtTL(c.fuelPerHour), note: '${fmtNum(c.fuelLph)} L × ${fmtTL(c.fuelPrice)}'),
        ResultRow('Personel maliyeti (saatlik)', fmtTL(c.personnelPerHour), note: 'Aylık ${fmtTL(c.personnelMonthly)} ÷ ${fmtNum(c.monthlyHours)} saat'),
        ResultRow('Bakım maliyeti (saatlik)', fmtTL(c.maintenanceTotalPerHour)),
        ResultRow('Amortisman maliyeti (saatlik)', fmtTL(c.depreciationPerHour)),
        ResultRow('Sigorta + finansman + genel (saatlik)', fmtTL(c.insurancePerHour + c.financePerHour + c.overheadPerHour)),
        const Divider(),
        ResultRow('TOPLAM GERÇEK MALİYET (saatlik)', fmtTL(c.totalPerHour), big: true),
        ResultRow('Başabaş çalışma fiyatı (KDV hariç, saat)', fmtTL(c.breakEvenPerHour), big: true),
      ], icon: Icons.calculate),
      Section('Sabit ve değişken gider ayrımı', [
        ResultRow('Aylık sabit giderler', fmtTL(c.fixedMonthly), note: 'Aylık çalışma saatine yalnızca bir kez dağıtılır'),
        ResultRow('Saatlik değişken giderler', fmtTL(c.variablePerHour), note: 'Yakıt + saat periyotlu bakım + saat bazlı amortisman'),
      ], icon: Icons.account_tree),
      Section('Ayrıntılı maliyet dökümü', [
        DataTable2(['Kalem', 'TL/saat', 'TL/ay'], [
          for (final r in c.breakdown()) [r[0] as String, fmtNum(r[1] as double), fmtNum(r[2] as double)],
          ['TOPLAM', fmtNum(c.totalPerHour), fmtNum(c.monthly)],
        ]),
        if (c.maintLines.isNotEmpty) ...[
          const Gap(10),
          const Text('Bakım kalemleri', style: TextStyle(fontWeight: FontWeight.bold)),
          for (final l in c.maintLines) ResultRow(l.label, fmtTL(l.value), note: l.note),
        ],
      ], icon: Icons.table_chart),
      DepSection(dep),
      PricingPanel(cost: c.totalPerHour, unitLabel: 'saat'),
    ]);
  }
}

class DepSection extends StatelessWidget {
  final DepResult dep;
  const DepSection(this.dep);

  @override
  Widget build(BuildContext context) {
    return Section('Amortisman ve değer kaybı', [
      ResultRow('Amortismana esas değer', fmtTL(dep.baseValue)),
      ResultRow('Kalan amortismana tabi değer', fmtTL(dep.depreciableAmount), note: 'Esas değer − tahmini satış değeri'),
      if (dep.perHour > 0) ResultRow('Saatlik amortisman', fmtTL(dep.perHour)),
      if (dep.perKm > 0) ResultRow('Kilometre başına amortisman', fmtTL(dep.perKm)),
      if (dep.perYear > 0) ResultRow('Yıllık amortisman / değer kaybı', fmtTL(dep.perYear)),
      if (dep.remainingUnit.isNotEmpty && dep.remainingLife > 0)
        ResultRow('Kalan ekonomik ömür', '${fmtNum(dep.remainingLife, decimals: 0)} ${dep.remainingUnit}'),
      const Divider(),
      ResultRow('Geçmiş değer kaybı (alış − güncel değer)', fmtTL(dep.pastDepreciation)),
      ResultRow('Gelecekteki tahmini değer kaybı', fmtTL(dep.depreciableAmount), note: 'Güncel değerden satış değerine'),
      const Text('Kredi anapara ödemesi ve faiz amortismana dahil değildir; ayrı kalemlerdir.', style: TextStyle(fontSize: 11)),
      if (dep.schedule.isNotEmpty) ...[
        const Gap(10),
        const Text('Tahmini değer tablosu', style: TextStyle(fontWeight: FontWeight.bold)),
        DataTable2(['Yıl', 'Başlangıç', 'Kayıp', 'Sonu'], [
          for (final s in dep.schedule.take(10))
            [fmtNum(s[0], decimals: 0), fmtNum(s[1], decimals: 0), fmtNum(s[2], decimals: 0), fmtNum(s[3], decimals: 0)]
        ]),
      ],
    ], icon: Icons.trending_down);
  }
}

class _TruckResult extends StatelessWidget {
  final Map<String, dynamic> data;
  const _TruckResult(this.data);

  @override
  Widget build(BuildContext context) {
    final fp = S.fuelPrice;
    final c = calcTruck(data, globalFuelPrice: fp);
    final tr = c.trip;
    return Column(children: [
      WarnBox(c.warnings),
      Section('Maliyet sonucu (aylık verilere göre)', [
        ResultRow('Kilometre başına maliyet', fmtTL(c.perKm), big: true),
        ResultRow('Saatlik maliyet', fmtTL(c.perHour)),
        ResultRow('Dakikalık maliyet', fmtTL(c.perMinute)),
        ResultRow('Ortalama sefer başına maliyet', fmtTL(c.perTripAvg), note: 'Aylık maliyet ÷ aylık sefer'),
        ResultRow('Günlük maliyet', fmtTL(c.daily)),
        ResultRow('Aylık maliyet', fmtTL(c.monthly), big: true),
        const Divider(),
        ResultRow('Yakıt (km başına, ort.)', fmtTL(c.fuelPerKmAvg)),
        ResultRow('Aylık yakıt', '${fmtNum(c.monthlyFuelLiters)} L · ${fmtTL(c.monthlyFuelCost)}'),
        ResultRow('Aylık sabit giderler', fmtTL(c.fixedMonthly)),
        ResultRow('Km başına değişken (lastik+bakım+amort.)', fmtTL(c.variablePerKm)),
      ], icon: Icons.calculate),
      if (tr != null)
        Section('Örnek sefer maliyeti', [
          ResultRow('Sefer mesafesi / süresi', '${fmtNum(tr.km, decimals: 0)} km · ${fmtHours(tr.minutes / 60)}'),
          ResultRow('Sefer yakıtı', '${fmtNum(tr.fuelLiters)} L · ${fmtTL(tr.fuelCost)}'),
          ResultRow('Sefer başına maliyet', fmtTL(tr.total), big: true),
          ResultRow('Ton başına maliyet', fmtTL(tr.perTon), note: '${fmtNum(tr.tons)} ton taşıma'),
          ResultRow('Ton-km başına maliyet', fmtTL(tr.perTonKm)),
          ResultRow('Metreküp başına maliyet', fmtTL(tr.perM3), note: tr.m3 > 0 ? '${fmtNum(tr.m3)} m³' : 'Kasa hacmi veya yoğunluk girin'),
        ], icon: Icons.route),
      Section('Ayrıntılı maliyet dökümü (aylık)', [
        DataTable2(['Kalem', 'TL/ay'], [
          for (final r in c.breakdown()) [r[0] as String, fmtNum(r[1] as double)],
          ['TOPLAM', fmtNum(c.monthly)],
        ]),
      ], icon: Icons.table_chart),
      DepSection(c.dep),
      if (tr != null) PricingPanel(cost: tr.total, unitLabel: 'sefer') else PricingPanel(cost: c.perTripAvg, unitLabel: 'sefer (ort.)'),
    ]);
  }
}
