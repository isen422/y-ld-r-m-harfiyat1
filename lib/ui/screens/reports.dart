import 'package:flutter/material.dart';

import '../../core/calc/finance.dart';
import '../../core/db.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/summary.dart';
import '../../services/files.dart';
import '../../services/pdf_service.dart';
import '../widgets/common.dart';
import 'finance.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String per = 'ay';

  List<ReportBlock> _blocks(Period p) {
    final cash = cashFor(p);
    final pl = plFor(p);
    final debts = debtsNow();
    final stats = fuelStatsByVehicle(Db.I.list(T.yakit), p);
    final jobs = Db.I.list(T.isKaydi).where((j) => j.s('durum') != 'İptal').toList();
    return [
      ReportBlock('Gelir ve gider (${p.label})', [
        ['Toplam gelir / tahsilat', fmtTL(cash.income)],
        ['Toplam işletme gideri', fmtTL(cash.operatingExpense)],
        ['Net', fmtTL(cash.operatingNet)],
        ['Net nakit akışı (kredi anapara dahil)', fmtTL(cash.net)],
      ]),
      ReportBlock('Kâr-zarar (${p.label})', [
        ['Tamamlanan iş geliri (KDV hariç)', fmtTL(pl.jobRevenue)],
        ['Diğer gelirler', fmtTL(pl.otherRevenue)],
        for (final e in pl.expenses.entries) ['Gider · ${e.key}', fmtTL(e.value)],
        [pl.profit >= 0 ? 'NET KÂR' : 'NET ZARAR', fmtTL(pl.profit)],
      ]),
      ReportBlock('Gider kalemleri', [
        for (final e in cash.expenseByCat.entries) [e.key, fmtTL(e.value)],
      ]),
      ReportBlock('Alacak ve borç', [
        ['Toplam alacak', fmtTL(debts.totalReceivables)],
        ['Toplam borç', fmtTL(debts.totalDebts)],
        ['Net', fmtTL(debts.net)],
      ]),
      ReportBlock('İş kârlılığı', [
        for (final j in jobs.where((j) => j.n('anlasilan_fiyat') > 0))
          [jobDef.titleOf(j), fmtTL(j.n('anlasilan_fiyat')), fmtTL(j.n('gerceklesen_maliyet')), fmtTL(jobProfit(j))]
      ], headers: ['İş', 'Anlaşılan', 'Maliyet', 'Kâr']),
      ReportBlock('Araç bazında yakıt', [
        for (final e in stats.entries)
          [refName(e.key), '${fmtNum(e.value.liters)} L', fmtTL(e.value.amount), e.value.hoursSpan > 0 ? '${fmtNum(e.value.perHour)} L/sa' : (e.value.kmSpan > 0 ? '${fmtNum(e.value.per100Km)} L/100km' : '-')]
      ], headers: ['Araç', 'Litre', 'Tutar', 'Tüketim']),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = periodFor(per, DateTime.now());
    return Scaffold(
      appBar: AppBar(title: const Text('Raporlar')),
      body: ValueListenableBuilder<int>(
        valueListenable: Db.I.changes,
        builder: (ctx, _, __) {
          final cash = cashFor(p);
          final pl = plFor(p);
          final jobs = Db.I.list(T.isKaydi).where((j) => j.s('durum') != 'İptal' && j.n('anlasilan_fiyat') > 0).toList();
          final saved = Db.I.list(T.maliyetKaydi).toList().reversed.toList();
          return ListView(children: [
            PeriodSelector(per, (v) => setState(() => per = v)),
            Section('Özet', [
              ResultRow('Gelir / tahsilat', fmtTL(cash.income), color: profitColor),
              ResultRow('İşletme gideri', fmtTL(cash.operatingExpense), color: lossColor),
              ResultRow('Net (nakit esaslı)', fmtTL(cash.operatingNet), color: pnColor(cash.operatingNet), big: true),
              ResultRow(pl.profit >= 0 ? 'Kâr-zarar: KÂR' : 'Kâr-zarar: ZARAR', fmtTL(pl.profit), color: pnColor(pl.profit), big: true),
            ], icon: Icons.summarize),
            Section('Gider dağılımı', [
              BarChartH([for (final e in (cash.expenseByCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))) MapEntry(e.key, e.value)], signColors: false)
            ], icon: Icons.pie_chart),
            Section('İş kârlılığı', [
              BarChartH([for (final j in jobs.take(12)) MapEntry(jobDef.titleOf(j), jobProfit(j))]),
            ], icon: Icons.bar_chart),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: FilledButton.icon(
                onPressed: () async {
                  final bytes = await PdfService.reportPdf('YÖNETİM RAPORU', _blocks(p));
                  final f = await Files.writeTemp('rapor_${isoDate(DateTime.now())}.pdf', bytes);
                  await Files.share([f], text: 'Yıldırım Hafriyat raporu (${p.label})');
                },
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('PDF RAPOR OLUŞTUR / PAYLAŞ'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: OutlinedButton.icon(
                onPressed: () async {
                  final f = await Files.exportAllXlsx();
                  await Files.share([f], text: 'Yıldırım Hafriyat tüm kayıtlar (Excel)');
                },
                icon: const Icon(Icons.table_view),
                label: const Text('Tüm kayıtları Excel (.xlsx) olarak dışa aktar'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: OutlinedButton.icon(
                onPressed: () => _csvDialog(context),
                icon: const Icon(Icons.description),
                label: const Text('CSV olarak dışa aktar'),
              ),
            ),
            Section('Kaydedilmiş maliyet hesapları', [
              const Text('"Bu hesabı bugünkü fiyatlarla kaydet" ile saklanan hesaplar; mazot fiyatı sonradan değişse de bu değerler değişmez.', style: TextStyle(fontSize: 11)),
              if (saved.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Kayıtlı hesap yok.')),
              for (final r in saved)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text('${r.s('ad')} · ${r.s('hesap')}'),
                  subtitle: Text('${fmtDateTime(DateTime.tryParse(r.s('tarih')))} · Mazot ${fmtTL(r.n('mazot_fiyati'))}'
                      '${r.n('uyari_sayisi') > 0 ? ' · ${r.n('uyari_sayisi').toInt()} eksik bilgi uyarısı vardı' : ''}'),
                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('${fmtTL(r.n('saatlik'))}/saat', style: const TextStyle(fontWeight: FontWeight.bold)),
                    if (r.n('km') > 0) Text('${fmtTL(r.n('km'))}/km', style: const TextStyle(fontSize: 11)),
                  ]),
                  onLongPress: () async {
                    if (await confirm(context, 'Kayıtlı hesap silinsin mi?')) await Db.I.delete(r);
                  },
                ),
            ], icon: Icons.history),
            const SizedBox(height: 30),
          ]);
        },
      ),
    );
  }

  Future<void> _csvDialog(BuildContext context) async {
    final type = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('CSV için kayıt türü'),
        children: [
          for (final e in Files.exportTypes.entries) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, e.key), child: Text(e.value)),
        ],
      ),
    );
    if (type == null) return;
    final f = await Files.exportCsv(type);
    await Files.share([f]);
  }
}
