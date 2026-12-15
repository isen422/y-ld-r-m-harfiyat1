import 'package:flutter/material.dart';

import '../../core/calc/finance.dart';
import '../../core/db.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../widgets/common.dart';
import 'records.dart';

/// İş takibi: devam eden, tamamlanan, ödenen, ödenmeyen işler ayrı listelenir
class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key});
  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> {
  String filter = 'devam';

  static const labels = {
    'devam': 'Devam eden',
    'tamam': 'Tamamlanan',
    'odenen': 'Ödenen',
    'odenmeyen': 'Ödenmeyen',
    'hepsi': 'Tümü',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('İş takibi')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecordFormScreen(jobDef))),
        icon: const Icon(Icons.add),
        label: const Text('Yeni iş'),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: Db.I.changes,
        builder: (ctx, _, __) {
          final kasa = Db.I.list(T.kasa);
          final all = Db.I.list(T.isKaydi).toList()..sort(jobDef.sort!);
          bool paid(Rec j) => j.n('anlasilan_fiyat') > 0 && jobRemaining(j, kasa) <= 0;
          int count(String f) => all.where((j) => _match(j, f, paid)).length;
          final list = all.where((j) => _match(j, filter, paid)).toList();
          return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: Row(children: [
                for (final e in labels.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('${e.value} (${count(e.key)})'),
                      selected: filter == e.key,
                      onSelected: (_) => setState(() => filter = e.key),
                    ),
                  ),
              ]),
            ),
            if (list.isEmpty) const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('Bu listede iş yok.'))),
            for (final j in list) _tile(context, j, kasa),
          ]);
        },
      ),
    );
  }

  bool _match(Rec j, String f, bool Function(Rec) paid) {
    switch (f) {
      case 'devam':
        return j.s('durum') == 'Devam ediyor' || j.s('durum').isEmpty;
      case 'tamam':
        return j.s('durum') == 'Tamamlandı';
      case 'odenen':
        return j.s('durum') != 'İptal' && paid(j);
      case 'odenmeyen':
        return j.s('durum') != 'İptal' && j.n('anlasilan_fiyat') > 0 && !paid(j);
      default:
        return true;
    }
  }

  Widget _tile(BuildContext context, Rec j, List<Rec> kasa) {
    final rem = jobRemaining(j, kasa);
    final profit = jobProfit(j);
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: ListTile(
        leading: const Icon(Icons.assignment),
        title: Text(jobDef.titleOf(j), style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${jobDef.subtitleOf!(j)}\nKalan alacak: ${fmtTL(rem)}'),
        isThreeLine: true,
        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(fmtTL(j.n('anlasilan_fiyat')), style: const TextStyle(fontWeight: FontWeight.bold)),
          if (j.n('gerceklesen_maliyet') > 0) Text('Kâr ${fmtTL(profit)}', style: TextStyle(fontSize: 11, color: pnColor(profit))),
        ]),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _JobDetail(j))),
      ),
    );
  }
}

/// İş ayrıntısı: standart ayrıntıya ek olarak tahsilat ekleme kısayolu
class _JobDetail extends StatelessWidget {
  final Rec job;
  const _JobDetail(this.job);

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      RecordDetailScreen(jobDef, job),
      Positioned(
        right: 16,
        bottom: 16,
        child: FloatingActionButton.extended(
          heroTag: 'tahsilat',
          onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => RecordFormScreen(cashDef, initial: {
                        'yon': 'gelir',
                        'kategori': 'İş tahsilatı',
                        'is_id': job.id.toString(),
                        'tutar': jobRemaining(job, Db.I.list(T.kasa)) > 0 ? jobRemaining(job, Db.I.list(T.kasa)).toStringAsFixed(2).replaceAll('.', ',') : '',
                      }))),
          icon: const Icon(Icons.payments),
          label: const Text('Tahsilat ekle'),
        ),
      ),
    ]);
  }
}
