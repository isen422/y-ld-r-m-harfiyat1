import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/calc/quote_calc.dart';
import '../../core/db.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/settings.dart';
import '../../services/files.dart';
import '../../services/pdf_service.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';

class QuoteListScreen extends StatelessWidget {
  const QuoteListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Teklifler')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const QuoteEditScreen())),
        icon: const Icon(Icons.add),
        label: const Text('Yeni teklif'),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: Db.I.changes,
        builder: (_, __, ___) {
          final l = Db.I.list(T.teklif).toList().reversed.toList();
          if (l.isEmpty) return const Center(child: Text('Henüz teklif yok.'));
          return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
            for (final r in l)
              Card(
                margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                child: ListTile(
                  leading: const Icon(Icons.request_quote),
                  title: Text('${r.s('no')} · ${refName(r.s('musteri_id'))}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(fmtDate(r.d('tarih') ?? r.created)),
                  trailing: Text(fmtTL(quoteTotals(r.data).total), style: const TextStyle(fontWeight: FontWeight.bold)),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => QuoteEditScreen(rec: r))),
                  onLongPress: () async {
                    if (await confirm(context, 'Teklif silinsin mi?')) await Db.I.delete(r);
                  },
                ),
              ),
          ]);
        },
      ),
    );
  }
}

class QuoteEditScreen extends StatefulWidget {
  final Rec? rec;
  final Map<String, dynamic>? prefill;
  const QuoteEditScreen({super.key, this.rec, this.prefill});

  @override
  State<QuoteEditScreen> createState() => _QuoteEditScreenState();
}

class _QuoteEditScreenState extends State<QuoteEditScreen> {
  late Map<String, dynamic> data;
  Rec? saved;

  static final List<FieldDef> _head = [
    const FieldDef('musteri_id', 'Müşteri', FT.ref, refType: T.musteri),
    FieldDef('tarih', 'Teklif tarihi', FT.date, def: () => isoDate(DateTime.now())),
    const FieldDef('aciklama', 'İşin açıklaması', FT.multiline),
  ];
  static final List<FieldDef> _tail = [
    FieldDef('iskonto', 'İskonto', FT.percent),
    FieldDef('kdv', 'KDV oranı', FT.percent, def: () => S.vatRate),
    FieldDef('gecerlilik', 'Teklif geçerlilik süresi', FT.number, unit: 'gün', def: () => 15),
    FieldDef('odeme', 'Ödeme şartları', FT.multiline,
        def: () => S.str('varsayilan_odeme', 'İş bitiminde nakit / banka havalesi ile ödenir.')),
    const FieldDef('notlar', 'Notlar', FT.multiline),
  ];

  @override
  void initState() {
    super.initState();
    saved = widget.rec;
    data = widget.rec != null
        ? Map<String, dynamic>.from(widget.rec!.data)
        : <String, dynamic>{...?widget.prefill};
    if (widget.rec == null) {
      data['no'] = nextQuoteNo(Db.I.list(T.teklif), DateTime.now());
    }
    data.putIfAbsent('kalemler', () => <Map<String, dynamic>>[]);
  }

  List<Map<String, dynamic>> get _items => (data['kalemler'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  Future<Rec> _save() async {
    // sayıları temizle
    final r = saved ?? Rec(type: T.teklif);
    r.data = Map<String, dynamic>.from(data);
    await Db.I.save(r);
    saved = r;
    return r;
  }

  Future<File> _pdfFile() async {
    final r = await _save();
    final bytes = await PdfService.quotePdf(r);
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'teklifler'));
    if (!await dir.exists()) await dir.create(recursive: true);
    final f = File(p.join(dir.path, '${r.s('no')}.pdf'));
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  @override
  Widget build(BuildContext context) {
    final t = quoteTotals(data);
    return Scaffold(
      appBar: AppBar(title: Text(data['no']?.toString() ?? 'Teklif'), actions: [
        IconButton(
            icon: const Icon(Icons.save),
            onPressed: () async {
              await _save();
              if (mounted) snack(context, 'Teklif kaydedildi.');
            }),
      ]),
      body: ListView(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(14, 8, 14, 0),
          child: Text('Teklifte yalnızca müşteriye gösterilecek fiyatlar yer alır; maliyetiniz ve kâr oranınız görünmez.',
              style: TextStyle(fontSize: 12)),
        ),
        Section('Teklif bilgileri', [FormFields(_head, data, () => setState(() {}))], icon: Icons.person),
        Section('Kalemler', [
          for (var i = 0; i < _items.length; i++)
            _QuoteItemRow(
              key: ObjectKey((data['kalemler'] as List)[i]),
              item: (data['kalemler'] as List)[i] as Map<String, dynamic>,
              onChanged: () => setState(() {}),
              onDelete: () {
                setState(() => (data['kalemler'] as List).removeAt(i));
              },
            ),
          OutlinedButton.icon(
              onPressed: () => setState(() => (data['kalemler'] as List)
                  .add(<String, dynamic>{'ad': '', 'miktar': 1, 'birim': 'm³', 'fiyat': ''})),
              icon: const Icon(Icons.add),
              label: const Text('Kalem ekle')),
        ], icon: Icons.list_alt),
        Section('İskonto, KDV ve şartlar', [FormFields(_tail, data, () => setState(() {}))], icon: Icons.rule),
        Section('Toplam', [
          ResultRow('Ara toplam', fmtTL(t.subtotal)),
          if (t.discount > 0) ResultRow('İskonto', '-${fmtTL(t.discount)}'),
          ResultRow('KDV hariç tutar', fmtTL(t.net)),
          ResultRow('KDV', fmtTL(t.vat)),
          ResultRow('GENEL TOPLAM', fmtTL(t.total), big: true),
        ], icon: Icons.calculate),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: Row(children: [
            Expanded(
                child: FilledButton.icon(
                    onPressed: t.lines.isEmpty
                        ? null
                        : () async {
                            final f = await _pdfFile();
                            if (mounted) snack(context, 'PDF kaydedildi: ${p.basename(f.path)}');
                          },
                    icon: const Icon(Icons.picture_as_pdf),
                    label: const Text('PDF KAYDET'))),
            const SizedBox(width: 8),
            Expanded(
                child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF25D366), foregroundColor: Colors.white),
                    onPressed: t.lines.isEmpty
                        ? null
                        : () async {
                            final f = await _pdfFile();
                            await Files.share([f],
                                text: '${S.companyName} fiyat teklifi (${data['no']}) ektedir.');
                          },
                    icon: const Icon(Icons.share),
                    label: const Text('WHATSAPP / PAYLAŞ'))),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(14, 0, 14, 30),
          child: Text('Paylaş düğmesi, telefonun paylaşım menüsünü açar; WhatsApp\'ı seçerek PDF\'i gönderebilirsiniz.',
              style: TextStyle(fontSize: 11)),
        ),
      ]),
    );
  }
}

class _QuoteItemRow extends StatefulWidget {
  final Map<String, dynamic> item;
  final VoidCallback onChanged;
  final VoidCallback onDelete;
  const _QuoteItemRow({super.key, required this.item, required this.onChanged, required this.onDelete});

  @override
  State<_QuoteItemRow> createState() => _QuoteItemRowState();
}

class _QuoteItemRowState extends State<_QuoteItemRow> {
  late final name = TextEditingController(text: widget.item['ad']?.toString() ?? '');
  late final qty = TextEditingController(text: rawNum(widget.item['miktar']));
  late final unit = TextEditingController(text: widget.item['birim']?.toString() ?? '');
  late final price = TextEditingController(text: rawNum(widget.item['fiyat'] is num ? _round(widget.item['fiyat'] as num) : widget.item['fiyat']));

  num _round(num v) => (v * 100).round() / 100;

  @override
  void dispose() {
    name.dispose();
    qty.dispose();
    unit.dispose();
    price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = toD(qty.text) * toD(price.text);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(border: Border.all(color: Theme.of(context).dividerColor), borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Row(children: [
          Expanded(
              child: TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Açıklama'),
                  onChanged: (s) {
                    widget.item['ad'] = s;
                    widget.onChanged();
                  })),
          IconButton(onPressed: widget.onDelete, icon: const Icon(Icons.delete_outline, color: Colors.red)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
              child: NumInput('Miktar', qty, onChanged: () {
            widget.item['miktar'] = qty.text;
            widget.onChanged();
          })),
          const SizedBox(width: 8),
          SizedBox(
              width: 80,
              child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                      controller: unit,
                      decoration: const InputDecoration(labelText: 'Birim'),
                      onChanged: (s) {
                        widget.item['birim'] = s;
                        widget.onChanged();
                      }))),
          const SizedBox(width: 8),
          Expanded(
              child: NumInput('Birim fiyat', price, suffix: 'TL', onChanged: () {
            widget.item['fiyat'] = price.text;
            widget.onChanged();
          })),
        ]),
        Align(alignment: Alignment.centerRight, child: Text('Toplam: ${fmtTL(total)}', style: const TextStyle(fontWeight: FontWeight.bold))),
      ]),
    );
  }
}
