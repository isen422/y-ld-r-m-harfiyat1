import 'package:flutter/material.dart';

import '../../core/calc/finance.dart';
import '../../core/db.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/maint_alerts.dart';
import '../../core/models.dart';
import '../widgets/common.dart';
import 'records.dart';

/// Bakım ve arıza takibi
class MaintScreen extends StatefulWidget {
  const MaintScreen({super.key});
  @override
  State<MaintScreen> createState() => _MaintScreenState();
}

class _MaintScreenState extends State<MaintScreen> {
  String? vehicle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bakım ve onarım')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => RecordFormScreen(maintDef, initial: {if (vehicle != null) 'makine_id': vehicle}))),
        icon: const Icon(Icons.add),
        label: const Text('Bakım / arıza kaydı'),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: Db.I.changes,
        builder: (ctx, _, __) {
          final machines = Db.I.list(T.makine);
          final alerts = maintenanceAlerts();
          var recs = Db.I.list(T.bakim).toList()..sort(maintDef.sort!);
          if (vehicle != null) recs = recs.where((r) => r.s('makine_id') == vehicle).toList();
          final total = recs.fold<double>(0, (a, r) => a + maintAmount(r));
          return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
            if (alerts.isNotEmpty)
              Section('Bakım uyarıları', [
                for (final a in alerts)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(a.overdue ? Icons.error : Icons.schedule, color: a.overdue ? lossColor : Colors.orange),
                    title: Text(a.message),
                  ),
              ], icon: Icons.notifications_active)
            else
              const Padding(
                  padding: EdgeInsets.fromLTRB(14, 10, 14, 0),
                  child: Text('Yaklaşan bakım yok. (Bakım kaydında "sonraki bakım saati/km/tarihi" girin.)', style: TextStyle(fontSize: 12))),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: DropdownButtonFormField<String?>(
                value: machines.any((m) => m.id.toString() == vehicle) ? vehicle : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Araç / makine (bakım geçmişi)'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Tüm araçlar')),
                  for (final m in machines) DropdownMenuItem<String?>(value: m.id.toString(), child: Text(machineName(m))),
                ],
                onChanged: (v) => setState(() => vehicle = v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              child: Text('Toplam bakım/onarım gideri: ${fmtTL(total)}  (${recs.length} kayıt)', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            if (vehicle != null) _CurrentReading(Db.I.byIdStr(vehicle)!),
            if (recs.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('Bakım kaydı yok.'))),
            for (final r in recs)
              Card(
                margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                child: ListTile(
                  leading: Icon(r.s('tur') == 'Arıza / tamir' ? Icons.warning_amber : Icons.build),
                  title: Text(maintDef.titleOf(r), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(maintDef.subtitleOf!(r)),
                  trailing: Text(fmtTL(maintAmount(r)), style: const TextStyle(fontWeight: FontWeight.bold)),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecordDetailScreen(maintDef, r))),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

class _CurrentReading extends StatelessWidget {
  final Rec m;
  const _CurrentReading(this.m);
  @override
  Widget build(BuildContext context) {
    final truck = isTruckType(m.s('tur'));
    final cur = currentReading(m);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      child: Text('Bilinen güncel sayaç: ${fmtNum(cur, decimals: 0)} ${truck ? 'km' : 'saat'}', style: const TextStyle(fontSize: 12)),
    );
  }
}

/// Personel yönetimi: kişiler, ödemeler, aylık özet
class StaffScreen extends StatelessWidget {
  const StaffScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Personel'),
          actions: [
            IconButton(
                tooltip: 'Personel ekle',
                icon: const Icon(Icons.person_add),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecordFormScreen(staffDef)))),
            IconButton(
                tooltip: 'Maaş / avans ödemesi',
                icon: const Icon(Icons.payments),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecordFormScreen(staffPayDef)))),
          ],
          bottom: const TabBar(tabs: [Tab(text: 'Personel'), Tab(text: 'Ödemeler'), Tab(text: 'Bu ay özet')]),
        ),
        body: ValueListenableBuilder<int>(
          valueListenable: Db.I.changes,
          builder: (ctx, _, __) {
            final staff = Db.I.list(T.personel).toList()..sort(staffDef.sort!);
            final pays = Db.I.list(T.personelOdeme).toList()..sort(staffPayDef.sort!);
            final per = periodKey(DateTime.now());
            double due = 0, paid = 0, adv = 0, rem = 0, employer = 0;
            for (final s in staff.where((s) => !s.b('pasif'))) {
              final sm = staffMonth(s, pays, per);
              due += sm.due;
              paid += sm.paid;
              adv += sm.advance;
              rem += sm.remaining;
              employer += staffEmployerCost(s);
            }
            return TabBarView(children: [
              ListView(padding: const EdgeInsets.only(bottom: 20), children: [
                if (staff.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('Personel yok. Üstteki + simgesiyle ekleyin.'))),
                for (final s in staff)
                  Card(
                    margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                    child: ListTile(
                      leading: const Icon(Icons.engineering),
                      title: Text(staffDef.titleOf(s), style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${staffDef.subtitleOf!(s)}\nSaatlik ${fmtTL(staffHourly(s))} · Günlük ${fmtTL(staffDaily(s))}'),
                      isThreeLine: true,
                      trailing: Text(fmtTL(staffEmployerCost(s)), style: const TextStyle(fontWeight: FontWeight.bold)),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecordDetailScreen(staffDef, s))),
                    ),
                  ),
              ]),
              ListView(children: [
                if (pays.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('Ödeme kaydı yok.'))),
                for (final p in pays)
                  Card(
                    margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                    child: ListTile(
                      leading: const Icon(Icons.payments),
                      title: Text(staffPayDef.titleOf(p), style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(staffPayDef.subtitleOf!(p)),
                      trailing: Text(fmtTL(p.n('tutar')), style: const TextStyle(fontWeight: FontWeight.bold)),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecordDetailScreen(staffPayDef, p))),
                    ),
                  ),
              ]),
              ListView(children: [
                Section('Aylık özet ($per)', [
                  ResultRow('Toplam işveren maliyeti (SGK, yemek, yol dahil)', fmtTL(employer)),
                  ResultRow('Hak edilen maaş + mesai + prim', fmtTL(due)),
                  ResultRow('Ödenen maaş', fmtTL(paid)),
                  ResultRow('Verilen avans', fmtTL(adv)),
                  const Divider(),
                  ResultRow('Kalan maaş', fmtTL(rem), big: true, color: rem > 0 ? lossColor : profitColor),
                ], icon: Icons.summarize),
                const Padding(padding: EdgeInsets.all(14), child: Text('Kalan maaş = hak ediş − ödenen − avans. Ödemeler gelir-gider modülüne personel gideri olarak otomatik yansır.', style: TextStyle(fontSize: 12))),
              ]),
            ]);
          },
        ),
      ),
    );
  }
}
