import 'package:flutter/material.dart';

import '../../core/calc/finance.dart';
import '../../core/db.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/settings.dart';
import '../../core/summary.dart';
import '../widgets/common.dart';
import 'records.dart';

Period periodFor(String key, DateTime now) {
  switch (key) {
    case 'gun':
      return Period.day(now);
    case 'hafta':
      return Period.week(now);
    case 'yil':
      return Period.year(now);
    case 'hepsi':
      return Period.all();
    default:
      return Period.month(now);
  }
}

class PeriodSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const PeriodSelector(this.value, this.onChanged, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'gun', label: Text('Bugün')),
            ButtonSegment(value: 'hafta', label: Text('Hafta')),
            ButtonSegment(value: 'ay', label: Text('Ay')),
            ButtonSegment(value: 'yil', label: Text('Yıl')),
            ButtonSegment(value: 'hepsi', label: Text('Tümü')),
          ],
          selected: {value},
          onSelectionChanged: (s) => onChanged(s.first),
        ),
      ),
    );
  }
}

/// Gelir-gider, nakit akışı, kâr-zarar ve kasa
class FinanceScreen extends StatelessWidget {
  final int initialTab;
  const FinanceScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gelir ve gider'),
          bottom: const TabBar(isScrollable: true, tabs: [
            Tab(text: 'Gelir-gider'),
            Tab(text: 'Nakit akışı / kasa'),
            Tab(text: 'Kâr-zarar'),
            Tab(text: 'Hareketler'),
          ]),
        ),
        floatingActionButton: Builder(builder: (ctx) {
          return FloatingActionButton.extended(
            onPressed: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => RecordFormScreen(cashDef))),
            icon: const Icon(Icons.add),
            label: const Text('Gelir / gider ekle'),
          );
        }),
        body: const TabBarView(children: [_IncomeExpense(), _CashFlow(), _ProfitLossTab(), _Movements()]),
      ),
    );
  }
}

class _IncomeExpense extends StatefulWidget {
  const _IncomeExpense();
  @override
  State<_IncomeExpense> createState() => _IncomeExpenseState();
}

class _IncomeExpenseState extends State<_IncomeExpense> {
  String per = 'ay';
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Db.I.changes,
      builder: (_, __, ___) {
        final s = cashFor(periodFor(per, DateTime.now()));
        final net = s.operatingNet;
        return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
          PeriodSelector(per, (v) => setState(() => per = v)),
          Section('Gelir ve gider (işletme)', [
            ResultRow('Toplam gelir / tahsilat', fmtTL(s.income), color: profitColor),
            ResultRow('Toplam işletme gideri', fmtTL(s.operatingExpense), color: lossColor, note: 'Kredi anapara, KDV ödemesi, yatırım ve şahsi çekişler hariç'),
            const Divider(),
            ResultRow('Net', fmtTL(net), big: true, color: pnColor(net)),
          ], icon: Icons.compare_arrows),
          Section('Gelir kalemleri', [
            BarChartH([for (final e in s.incomeByCat.entries) MapEntry(e.key, e.value)], signColors: false),
          ]),
          Section('Gider kalemleri', [
            BarChartH([
              for (final e in (s.expenseByCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))) MapEntry(e.key, e.value)
            ], signColors: false),
          ]),
        ]);
      },
    );
  }
}

class _CashFlow extends StatefulWidget {
  const _CashFlow();
  @override
  State<_CashFlow> createState() => _CashFlowState();
}

class _CashFlowState extends State<_CashFlow> {
  String per = 'ay';
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Db.I.changes,
      builder: (_, __, ___) {
        final s = cashFor(periodFor(per, DateTime.now()));
        final bal = balancesNow();
        final debts = debtsNow();
        return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
          PeriodSelector(per, (v) => setState(() => per = v)),
          Section('Nakit akışı (kredi anapara dahil tüm giriş-çıkışlar)', [
            ResultRow('Nakit girişi', fmtTL(s.income), color: profitColor),
            ResultRow('Nakit çıkışı', fmtTL(s.expense), color: lossColor),
            ResultRow('Net nakit akışı', fmtTL(s.net), big: true, color: pnColor(s.net)),
            const Divider(),
            for (final e in s.inByMethod.entries) ResultRow('Giriş · ${e.key}', fmtTL(e.value)),
            for (final e in s.outByMethod.entries) ResultRow('Çıkış · ${e.key}', fmtTL(e.value)),
          ], icon: Icons.waterfall_chart),
          Section('Kasa bakiyeleri (açılıştan bugüne)', [
            for (final e in bal.entries)
              ResultRow(e.key, fmtTL(e.value), big: e.key.startsWith('Toplam'), color: e.key.startsWith('Toplam') ? pnColor(e.value) : null),
            const Text('Kredi kartı harcaması, henüz ödenmemiş kart borcudur.', style: TextStyle(fontSize: 11)),
            const Gap(6),
            OutlinedButton.icon(
              icon: const Icon(Icons.edit),
              label: const Text('Açılış bakiyelerini ayarla'),
              onPressed: () => _openingDialog(context),
            ),
          ], icon: Icons.account_balance_wallet),
          Section('Alacak ve borç durumu', [
            ResultRow('İş alacakları', fmtTL(debts.jobReceivables)),
            ResultRow('Diğer alacaklar', fmtTL(debts.otherReceivables)),
            ResultRow('Borçlar', fmtTL(debts.debts)),
            ResultRow('Ödenecek personel maaşı (bu ay)', fmtTL(debts.staffDue)),
            const Divider(),
            ResultRow('Net alacak − borç', fmtTL(debts.net), big: true, color: pnColor(debts.net)),
          ], icon: Icons.swap_horiz),
        ]);
      },
    );
  }

  Future<void> _openingDialog(BuildContext context) async {
    final cash = TextEditingController(text: rawNum(S.n('kasa_acilis_nakit')));
    final bank = TextEditingController(text: rawNum(S.n('kasa_acilis_banka')));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Açılış bakiyeleri'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: cash, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nakit kasa', suffixText: 'TL')),
          const SizedBox(height: 10),
          TextField(controller: bank, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Banka', suffixText: 'TL')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet')),
        ],
      ),
    );
    if (ok == true) {
      await S.put('kasa_acilis_nakit', (parseNum(cash.text) ?? 0).toString());
      await S.put('kasa_acilis_banka', (parseNum(bank.text) ?? 0).toString());
    }
  }
}

class _ProfitLossTab extends StatefulWidget {
  const _ProfitLossTab();
  @override
  State<_ProfitLossTab> createState() => _ProfitLossTabState();
}

class _ProfitLossTabState extends State<_ProfitLossTab> {
  String per = 'ay';
  bool dep = false;
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Db.I.changes,
      builder: (_, __, ___) {
        final p = periodFor(per, DateTime.now());
        final pl = plFor(p, withDepreciation: dep);
        return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
          PeriodSelector(per, (v) => setState(() => per = v)),
          SwitchListTile(
            title: const Text('Amortismanı gider olarak ekle'),
            subtitle: const Text('Makine profillerindeki aylık amortisman tutarı döneme orantılanır'),
            value: dep,
            onChanged: (v) => setState(() => dep = v),
          ),
          Section('Kâr-zarar (tamamlanan işler esaslı)', [
            ResultRow('Tamamlanan iş geliri (KDV hariç)', fmtTL(pl.jobRevenue), color: profitColor),
            if (pl.otherRevenue > 0) ResultRow('Diğer gelirler', fmtTL(pl.otherRevenue), color: profitColor),
            ResultRow('Toplam gelir', fmtTL(pl.revenue), big: true),
            const Divider(),
            for (final e in pl.expenses.entries) ResultRow(e.key, '-${fmtTL(e.value)}', color: lossColor),
            if (pl.depreciation > 0) ResultRow('Amortisman', '-${fmtTL(pl.depreciation)}', color: lossColor),
            ResultRow('Toplam gider', fmtTL(pl.totalExpense), big: true),
            const Divider(),
            ResultRow(pl.profit >= 0 ? 'NET KÂR' : 'NET ZARAR', fmtTL(pl.profit), big: true, color: pnColor(pl.profit)),
          ], icon: Icons.trending_up),
          Section('Nasıl hesaplanır?', const [
            Text(
                '• KDV kâr sayılmaz; gelir KDV hariç iş bedelidir.\n'
                '• Kredi anapara ödemesi, KDV ödemesi, yatırım ve şahsi çekişler gider değildir.\n'
                '• Kredi faizi gider olarak girilir; amortisman ayrıca eklenir (aynı gider iki kez sayılmaz).\n'
                '• Vergi sonrası net kâr yalnızca vergi oranı girilmişse hesaplanır (Ayarlar).',
                style: TextStyle(fontSize: 12.5)),
          ], icon: Icons.info_outline),
          if (S.incomeTaxRate != null)
            Section('Vergi sonrası', [
              ResultRow('Vergi oranı', fmtPct(S.incomeTaxRate)),
              ResultRow('Vergi sonrası net kâr', fmtTL(pl.profit > 0 ? pl.profit * (1 - S.incomeTaxRate! / 100) : pl.profit),
                  big: true, color: pnColor(pl.profit)),
            ]),
        ]);
      },
    );
  }
}

class _Movements extends StatelessWidget {
  const _Movements();
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Db.I.changes,
      builder: (_, __, ___) {
        final l = Db.I.list(T.kasa).toList()..sort(cashDef.sort!);
        if (l.isEmpty) return const Center(child: Text('Hareket yok. Sağ alttaki düğmeyle ekleyin.'));
        return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Yakıt, bakım ve personel ödemeleri kendi modüllerinden otomatik gelir; burada tekrar girmeyin.', style: TextStyle(fontSize: 12)),
          ),
          for (final r in l)
            Card(
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: ListTile(
                leading: Icon(r.s('yon') == 'gelir' ? Icons.arrow_downward : Icons.arrow_upward,
                    color: r.s('yon') == 'gelir' ? profitColor : lossColor),
                title: Text(cashDef.titleOf(r), style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(cashDef.subtitleOf!(r)),
                trailing: Text(fmtTL(r.n('tutar')),
                    style: TextStyle(fontWeight: FontWeight.bold, color: r.s('yon') == 'gelir' ? profitColor : lossColor)),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecordDetailScreen(cashDef, r))),
              ),
            ),
        ]);
      },
    );
  }
}

/// Alacak ve borç takibi
class DebtScreen extends StatelessWidget {
  const DebtScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Alacak ve borç'),
          bottom: const TabBar(tabs: [Tab(text: 'Özet'), Tab(text: 'İş alacakları'), Tab(text: 'Alacak / borç')]),
        ),
        floatingActionButton: Builder(builder: (ctx) {
          return FloatingActionButton.extended(
            onPressed: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => RecordFormScreen(debtDef))),
            icon: const Icon(Icons.add),
            label: const Text('Alacak / borç ekle'),
          );
        }),
        body: TabBarView(children: [
          ValueListenableBuilder<int>(
            valueListenable: Db.I.changes,
            builder: (_, __, ___) {
              final d = debtsNow();
              return ListView(children: [
                Section('Alacaklar', [
                  ResultRow('İş alacakları (KDV dahil kalan)', fmtTL(d.jobReceivables)),
                  ResultRow('Diğer alacaklar', fmtTL(d.otherReceivables)),
                  ResultRow('Toplam alacak', fmtTL(d.totalReceivables), big: true, color: profitColor),
                ], icon: Icons.south_west),
                Section('Borçlar', [
                  ResultRow('Borçlar', fmtTL(d.debts)),
                  ResultRow('Personel kalan maaş (bu ay)', fmtTL(d.staffDue)),
                  ResultRow('Toplam borç', fmtTL(d.totalDebts), big: true, color: lossColor),
                ], icon: Icons.north_east),
                Section('Net durum', [ResultRow('Alacak − borç', fmtTL(d.net), big: true, color: pnColor(d.net))]),
              ]);
            },
          ),
          ValueListenableBuilder<int>(
            valueListenable: Db.I.changes,
            builder: (ctx, __, ___) {
              final kasa = Db.I.list(T.kasa);
              final jobs = Db.I.list(T.isKaydi).where((j) => jobRemaining(j, kasa) > 0 && j.s('durum') != 'İptal').toList();
              if (jobs.isEmpty) return const Center(child: Text('Tahsil edilmemiş iş yok.'));
              return ListView(children: [
                for (final j in jobs)
                  Card(
                    margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                    child: ListTile(
                      leading: const Icon(Icons.assignment_late),
                      title: Text(jobDef.titleOf(j), style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('Vade: ${fmtDate(j.d('odeme_tarihi'))} · Alınan ${fmtTL(jobReceived(j, kasa))}'),
                      trailing: Text(fmtTL(jobRemaining(j, kasa)), style: const TextStyle(fontWeight: FontWeight.bold, color: lossColor)),
                      onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => RecordDetailScreen(jobDef, j))),
                    ),
                  ),
              ]);
            },
          ),
          ValueListenableBuilder<int>(
            valueListenable: Db.I.changes,
            builder: (ctx, __, ___) {
              final l = Db.I.list(T.alacakBorc).toList()..sort(debtDef.sort!);
              if (l.isEmpty) return const Center(child: Text('Kayıt yok.'));
              return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
                for (final r in l)
                  Card(
                    margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                    child: ListTile(
                      leading: Icon(r.s('tur') == 'Alacak' ? Icons.south_west : Icons.north_east,
                          color: r.s('tur') == 'Alacak' ? profitColor : lossColor),
                      title: Text(debtDef.titleOf(r), style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(debtDef.subtitleOf!(r)),
                      trailing: Text(fmtTL(abRemaining(r)), style: const TextStyle(fontWeight: FontWeight.bold)),
                      onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => RecordDetailScreen(debtDef, r))),
                    ),
                  ),
              ]);
            },
          ),
        ]),
      ),
    );
  }
}
