import 'package:flutter/material.dart';

import '../../core/calc/finance.dart';
import '../../core/db.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/maint_alerts.dart';
import '../../core/settings.dart';
import '../../core/summary.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'analysis.dart';
import 'calculator.dart';
import 'depreciation_screen.dart';
import 'excavation.dart';
import 'finance.dart';
import 'fuel.dart';
import 'jobs.dart';
import 'machines.dart';
import 'maint_staff.dart';
import 'quote.dart';
import 'records.dart';
import 'reports.dart';
import 'settings_screen.dart';

class _Mod {
  final String title;
  final IconData icon;
  final WidgetBuilder page;
  const _Mod(this.title, this.icon, this.page);
}

final List<_Mod> _modules = [
  _Mod('Genel hesap makinesi', Icons.calculate, (_) => const CalculatorScreen()),
  _Mod('Kepçe maliyet hesaplama', Icons.agriculture, (_) => const MachineListScreen(MachineKind.loader, 'Kepçe maliyet hesaplama')),
  _Mod('Kamyon maliyet hesaplama', Icons.local_shipping, (_) => const MachineListScreen(MachineKind.truck, 'Kamyon maliyet hesaplama')),
  _Mod('Hafriyat maliyet hesaplama', Icons.terrain, (_) => const ExcavationScreen()),
  _Mod('İş makinesi maliyet hesaplama', Icons.precision_manufacturing, (_) => const MachineListScreen(MachineKind.all, 'İş makineleri ve araçlar')),
  _Mod('Yakıt hesaplama', Icons.local_gas_station, (_) => const FuelScreen()),
  _Mod('Personel maliyetleri', Icons.engineering, (_) => const StaffScreen()),
  _Mod('Bakım ve onarım', Icons.build, (_) => const MaintScreen()),
  _Mod('Amortisman hesaplama', Icons.trending_down, (_) => const DepreciationScreen()),
  _Mod('Teklif hazırlama', Icons.request_quote, (_) => const QuoteListScreen()),
  _Mod('Müşteri kayıtları', Icons.people_alt, (_) => RecordListScreen(customerDef)),
  _Mod('İş takibi', Icons.assignment, (_) => const JobsScreen()),
  _Mod('Gelir ve gider takibi', Icons.account_balance_wallet, (_) => const FinanceScreen()),
  _Mod('Alacak ve borç takibi', Icons.swap_horiz, (_) => const DebtScreen()),
  _Mod('Kâr ve zarar hesaplama', Icons.trending_up, (_) => const FinanceScreen(initialTab: 2)),
  _Mod('Analiz ve karşılaştırma', Icons.insights, (_) => const AnalysisScreen()),
  _Mod('Raporlar', Icons.bar_chart, (_) => const ReportsScreen()),
  _Mod('Ayarlar', Icons.settings, (_) => const SettingsScreen()),
];

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          Image.asset('assets/images/logo.png', width: 30, height: 30),
          const SizedBox(width: 10),
          const Expanded(child: Text('YILDIRIM HAFRİYAT PRO', overflow: TextOverflow.ellipsis)),
        ]),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: Db.I.changes,
        builder: (ctx, _, __) {
          final now = DateTime.now();
          final periods = [
            ('Bugün', Period.day(now)),
            ('Bu hafta', Period.week(now)),
            ('Bu ay', Period.month(now)),
            ('Bu yıl', Period.year(now)),
          ];
          final alerts = maintenanceAlerts();
          final debts = debtsNow();
          final w = MediaQuery.of(context).size.width;
          final cols = w > 900 ? 5 : (w > 600 ? 4 : 2);
          return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            if (S.fuelPrice <= 0)
              Card(
                color: const Color(0xFFFFF3CD),
                margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: ListTile(
                  leading: const Icon(Icons.warning_amber, color: Color(0xFF8A6500)),
                  title: const Text('Mazot litre fiyatını girin', style: TextStyle(color: Color(0xFF5C4300), fontWeight: FontWeight.bold)),
                  subtitle: const Text('Maliyet hesapları için gerekli.', style: TextStyle(color: Color(0xFF5C4300))),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FuelScreen())),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Text('Kazanç, gider ve net kâr (işletme, KDV ve kredi anapara hariç)', style: Theme.of(context).textTheme.bodySmall),
            ),
            SizedBox(
              height: 150,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  for (final p in periods) _PeriodCard(p.$1, cashFor(p.$2)),
                ],
              ),
            ),
            if (alerts.isNotEmpty)
              Card(
                margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                color: const Color(0xFFFFEBEE),
                child: ListTile(
                  leading: const Icon(Icons.notifications_active, color: lossColor),
                  title: Text('${alerts.length} bakım uyarısı', style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                  subtitle: Text(alerts.first.message, style: const TextStyle(color: Colors.black87)),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MaintScreen())),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(children: [
                Expanded(child: BigStat('Toplam alacak', fmtTL(debts.totalReceivables), color: profitColor, icon: Icons.south_west)),
                const SizedBox(width: 8),
                Expanded(child: BigStat('Toplam borç', fmtTL(debts.totalDebts), color: lossColor, icon: Icons.north_east)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(children: [
                Expanded(child: BigStat('Mazot fiyatı', S.fuelPrice > 0 ? '${fmtTL(S.fuelPrice)}/L' : '-', icon: Icons.local_gas_station)),
                const SizedBox(width: 8),
                Expanded(child: BigStat('Kasa (nakit+banka)', fmtTL(balancesNow()['Toplam (nakit + banka)']), icon: Icons.account_balance_wallet)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: GridView.count(
                crossAxisCount: cols,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.25,
                children: [for (final m in _modules) _Tile(m)],
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  final String title;
  final FinanceSummary s;
  const _PeriodCard(this.title, this.s);

  @override
  Widget build(BuildContext context) {
    final net = s.operatingNet;
    return Container(
      width: 220,
      margin: const EdgeInsets.all(4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAnthracite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kYellow.withAlpha(120)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: kYellow, fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 6),
        _line('Kazanç', fmtTL(s.income), Colors.greenAccent),
        _line('Gider', fmtTL(s.operatingExpense), Colors.redAccent.shade100),
        const Divider(color: Colors.white24, height: 12),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text('${net >= 0 ? '' : ''}${fmtTL(net)}',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: net >= 0 ? Colors.greenAccent : Colors.redAccent)),
        ),
        Text(net >= 0 ? 'Net kâr' : 'Net zarar', style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ]),
    );
  }

  Widget _line(String a, String b, Color c) => Row(children: [
        Expanded(child: Text(a, style: const TextStyle(color: Colors.white70, fontSize: 12))),
        Text(b, style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 13)),
      ]);
}

class _Tile extends StatelessWidget {
  final _Mod m;
  const _Tile(this.m);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).brightness == Brightness.dark ? kAnthracite : Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: m.page)),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(color: kYellow, shape: BoxShape.circle),
              child: Icon(m.icon, color: Colors.black, size: 28),
            ),
            const SizedBox(height: 8),
            Text(m.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ]),
        ),
      ),
    );
  }
}
