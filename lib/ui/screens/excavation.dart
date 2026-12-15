import 'package:flutter/material.dart';

import '../../core/calc/excavation.dart';
import '../../core/calc/machine_cost.dart';
import '../../core/calc/pricing.dart';
import '../../core/calc/truck_cost.dart';
import '../../core/db.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/settings.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import '../widgets/pricing_panel.dart';
import 'quote.dart';

final List<FieldDef> _excFields = [
  const FieldDef('ad', 'Hesap / iş adı', FT.text, group: 'Genel'),
  const FieldDef('musteri_id', 'Müşteri (isteğe bağlı)', FT.ref, refType: T.musteri),
  const FieldDef('kepce_id', 'Kepçe / yükleyici profili', FT.ref, refType: T.makine, group: 'Makine ve araçlar'),
  const FieldDef('kamyon_id', 'Kamyon profili', FT.ref, refType: T.makine),
  const FieldDef('kepce_sayisi', 'Kepçe sayısı', FT.number, group: 'Miktar ve araç sayısı'),
  const FieldDef('kamyon_sayisi', 'Kamyon sayısı', FT.number),
  const FieldDef('miktar_m3', 'Hafriyat miktarı', FT.number, unit: 'm³'),
  const FieldDef('miktar_ton', 'Hafriyat miktarı', FT.number, unit: 'ton'),
  const FieldDef('yogunluk', 'Malzeme yoğunluğu', FT.number, unit: 'ton/m³', hint: 'Toprak ≈ 1,6 – 1,9'),
  const FieldDef('kamyon_kapasite_ton', 'Kamyon kapasitesi (boşsa profilden)', FT.number, unit: 'ton'),
  const FieldDef('kamyon_kapasite_m3', 'Kamyon kasa hacmi (boşsa profilden)', FT.number, unit: 'm³'),
  const FieldDef('sefer_sayisi', 'Toplam sefer sayısı (boşsa otomatik)', FT.number),
  const FieldDef('git_km', 'Tek yön taşıma mesafesi', FT.number, unit: 'km', group: 'Mesafe ve süreler'),
  const FieldDef('don_km', 'Dönüş mesafesi', FT.number, unit: 'km'),
  const FieldDef('yukleme_dk', 'Yükleme süresi', FT.number, unit: 'dk'),
  const FieldDef('bosaltma_dk', 'Boşaltma süresi', FT.number, unit: 'dk'),
  const FieldDef('gidis_dk', 'Gidiş yolculuk süresi', FT.number, unit: 'dk'),
  const FieldDef('donus_dk', 'Dönüş yolculuk süresi', FT.number, unit: 'dk'),
  const FieldDef('bekleme_dk', 'Bekleme süresi', FT.number, unit: 'dk'),
  const FieldDef('dokum_sefer', 'Döküm sahası ücreti (sefer başına)', FT.money, group: 'Ek giderler'),
  const FieldDef('dokum_m3', 'Döküm sahası ücreti (m³ başına)', FT.money),
  const FieldDef('nakliye', 'Makine nakliye ücreti', FT.money),
  const FieldDef('ilave_personel', 'İlave personel giderleri', FT.money),
  const FieldDef('diger', 'Diğer giderler', FT.money),
  FieldDef('kepce_tum_sure', 'Kepçe, işin tüm süresince sahada kalır (kapalıysa yalnızca yükleme süresi)', FT.boolean,
      def: () => true),
];

class ExcavationListScreen extends StatelessWidget {
  const ExcavationListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kayıtlı hafriyat hesapları')),
      body: ValueListenableBuilder<int>(
        valueListenable: Db.I.changes,
        builder: (_, __, ___) {
          final l = Db.I.list(T.hafriyat).toList().reversed.toList();
          if (l.isEmpty) return const Center(child: Text('Kayıtlı hesap yok.'));
          return ListView(children: [
            for (final r in l)
              Card(
                margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                child: ListTile(
                  leading: const Icon(Icons.terrain),
                  title: Text(r.s('ad').isEmpty ? 'Hesap #${r.id}' : r.s('ad')),
                  subtitle: Text('${fmtDate(r.updated)} · ${fmtNum(r.n('miktar_m3'), decimals: 0)} m³'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (await confirm(context, 'Hesap silinsin mi?')) await Db.I.delete(r);
                    },
                  ),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ExcavationScreen(rec: r))),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

class ExcavationScreen extends StatefulWidget {
  final Rec? rec;
  const ExcavationScreen({super.key, this.rec});

  @override
  State<ExcavationScreen> createState() => _ExcavationScreenState();
}

class _ExcavationScreenState extends State<ExcavationScreen> {
  late Map<String, dynamic> data;
  Rec? saved;
  PricingResult? price;

  @override
  void initState() {
    super.initState();
    saved = widget.rec;
    data = widget.rec != null ? Map<String, dynamic>.from(widget.rec!.data) : <String, dynamic>{};
    data.putIfAbsent('kepce_sayisi', () => 1);
    data.putIfAbsent('kamyon_sayisi', () => 1);
    if (!data.containsKey('kepce_id')) {
      final l = Db.I.list(T.makine).where((m) => !isTruckType(m.s('tur'))).toList();
      if (l.isNotEmpty) data['kepce_id'] = l.first.id.toString();
    }
    if (!data.containsKey('kamyon_id')) {
      final l = Db.I.list(T.makine).where((m) => isTruckType(m.s('tur'))).toList();
      if (l.isNotEmpty) data['kamyon_id'] = l.first.id.toString();
    }
  }

  Future<Rec> _save() async {
    final r = saved ?? Rec(type: T.hafriyat);
    if (!hasValue(data['ad'])) data['ad'] = 'Hafriyat hesabı ${fmtDate(DateTime.now())}';
    r.data = Map<String, dynamic>.from(data);
    await Db.I.save(r);
    saved = r;
    return r;
  }

  @override
  Widget build(BuildContext context) {
    final fp = S.fuelPrice;
    final loaderRec = Db.I.byIdStr(data['kepce_id']?.toString());
    final truckRec = Db.I.byIdStr(data['kamyon_id']?.toString());
    final loader = loaderRec == null ? null : calcMachine(loaderRec.data, globalFuelPrice: fp);
    final truck = truckRec == null ? null : calcTruck(truckRec.data, globalFuelPrice: fp);
    final e = calcExcavation(data, loader: loader, truck: truck);
    final warnings = <String>[
      if (fp <= 0) 'Genel mazot fiyatı girilmemiş (Ayarlar).',
      if (loader != null) ...loader.warnings.map((w) => 'Kepçe profili: $w'),
      if (truck != null) ...truck.warnings.map((w) => 'Kamyon profili: $w'),
      ...e.warnings,
    ];
    final anyInput = hasValue(data['miktar_m3']) || hasValue(data['miktar_ton']);

    return Scaffold(
      appBar: AppBar(title: const Text('Hafriyat maliyeti'), actions: [
        IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: 'Kayıtlı hesaplar',
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const ExcavationListScreen()))),
        IconButton(
            icon: const Icon(Icons.save),
            tooltip: 'Hesabı kaydet',
            onPressed: () async {
              await _save();
              if (mounted) snack(context, 'Hesap kaydedildi.');
            }),
      ]),
      body: ListView(children: [
        Section('Giriş bilgileri', [FormFields(_excFields, data, () => setState(() {}))], icon: Icons.edit_note),
        if (anyInput) ...[
          WarnBox(warnings),
          Section('Bir kamyon hafriyatın maliyeti', [
            ResultRow('Sefer sayısı', '${e.trips}', note: '${fmtNum(e.tonsPerTrip)} ton / sefer'),
            ResultRow('Sadece kamyon maliyeti (sefer başına)', fmtTL(e.truckPerTrip)),
            ResultRow('Kepçe dahil sefer maliyeti', fmtTL(e.tripWithLoader), big: true),
            ResultRow('Bir kamyon hafriyatın toplam maliyeti', fmtTL(e.perTrip),
                big: true, note: 'Tüm iş maliyeti ÷ sefer (döküm ve ek giderler dahil)'),
          ], icon: Icons.local_shipping),
          Section('İşin tamamı', [
            ResultRow('Toplam iş süresi', fmtHours(e.durationHours), note: 'Darboğaz: ${e.bottleneck}'),
            ResultRow('Sadece kamyon maliyeti', fmtTL(e.truckCost)),
            ResultRow('Sadece kepçe maliyeti', fmtTL(e.loaderCost),
                note: 'Kepçe ${fmtNum(e.loaderBilledHours)} saat (bir kez hesaplandı)'),
            ResultRow('Döküm sahası', fmtTL(e.dumpCost)),
            ResultRow('Makine nakliye', fmtTL(e.mobilization)),
            ResultRow('İlave personel', fmtTL(e.extraPersonnel)),
            ResultRow('Diğer giderler', fmtTL(e.other)),
            const Divider(),
            ResultRow('İŞİN TAMAMININ MALİYETİ', fmtTL(e.total), big: true),
            ResultRow('Metreküp başına maliyet', fmtTL(e.perM3)),
            ResultRow('Ton başına maliyet', fmtTL(e.perTon)),
            const Divider(),
            ResultRow('Toplam yakıt tüketimi', '${fmtNum(e.fuelLitersTotal)} L · ${fmtTL(e.fuelCostTotal)}'),
            ResultRow('Toplam personel maliyeti', fmtTL(e.personnelTotal)),
            ResultRow('Toplam amortisman', fmtTL(e.depreciationTotal)),
          ], icon: Icons.summarize),
          Section('Kepçe süresi kontrolü', [
            ResultRow('Aktif yükleme süresi', fmtHours(e.loaderActiveHours)),
            ResultRow('Sahada kalış (kepçe × iş süresi)', fmtHours(e.loaderSiteHours)),
            ResultRow('Faturalanan kepçe süresi', fmtHours(e.loaderBilledHours)),
            const Text('Birden fazla kamyon çalışsa da kepçe süresi her kamyon için tekrar eklenmez.',
                style: TextStyle(fontSize: 11)),
          ], icon: Icons.verified),
          PricingPanel(cost: e.total, unitLabel: 'iş', onResult: (i, r) {
            final o = price;
            if (o == null || o.netPrice != r.netPrice || o.operatingProfit != r.operatingProfit) {
              setState(() => price = r);
            }
          }),
          Section('Müşteriye verilecek teklif ve net kâr', [
            Builder(builder: (_) {
              final p = price;
              if (p == null) return const SizedBox();
              return Column(children: [
                ResultRow('Müşteriye verilecek teklif (KDV hariç)', fmtTL(p.netPrice), big: true),
                ResultRow('KDV dahil', fmtTL(p.grossPrice)),
                ResultRow('Tahmini net işletme kârı', fmtTL(p.operatingProfit),
                    big: true, color: pnColor(p.operatingProfit)),
                ResultRow('Metreküp başına satış (KDV hariç)', fmtTL(e.m3 > 0 ? p.netPrice / e.m3 : 0)),
                ResultRow('Ton başına satış (KDV hariç)', fmtTL(e.tons > 0 ? p.netPrice / e.tons : 0)),
              ]);
            }),
            const Gap(8),
            Row(children: [
              Expanded(
                  child: OutlinedButton.icon(
                      onPressed: price == null
                          ? null
                          : () async {
                              final r = await _save();
                              final job = Rec(type: T.isKaydi, data: {
                                'baslik': r.s('ad'),
                                'musteri_id': r.s('musteri_id'),
                                'baslangic': isoDate(DateTime.now()),
                                'durum': 'Devam ediyor',
                                'anlasilan_fiyat': price!.netPrice,
                                'kdv_orani': S.vatRate,
                                'teorik_maliyet': e.total,
                                'sefer': e.trips,
                                'calisma_saat': e.durationHours,
                                'araclar': [
                                  if (loaderRec != null) loaderRec.id.toString(),
                                  if (truckRec != null) truckRec.id.toString(),
                                ],
                                'aciklama': '${fmtNum(e.m3, decimals: 0)} m³ / ${fmtNum(e.tons, decimals: 0)} ton hafriyat',
                              });
                              await Db.I.save(job);
                              if (mounted) snack(context, 'İş kaydı oluşturuldu (İş takibi).');
                            },
                      icon: const Icon(Icons.assignment_add),
                      label: const Text('İş olarak kaydet'))),
              const SizedBox(width: 8),
              Expanded(
                  child: FilledButton.icon(
                      onPressed: price == null
                          ? null
                          : () {
                              Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => QuoteEditScreen(prefill: {
                                            'musteri_id': data['musteri_id'],
                                            'aciklama': data['ad'],
                                            'kalemler': [
                                              {
                                                'ad': 'Hafriyat ve nakliye hizmeti',
                                                'miktar': e.m3 > 0 ? e.m3 : (e.tons > 0 ? e.tons : 1),
                                                'birim': e.m3 > 0 ? 'm³' : (e.tons > 0 ? 'ton' : 'iş'),
                                                'fiyat': e.m3 > 0
                                                    ? price!.listPrice / e.m3
                                                    : (e.tons > 0 ? price!.listPrice / e.tons : price!.listPrice),
                                              }
                                            ],
                                            'iskonto': price!.discountAmount > 0 ? 100 * price!.discountAmount / price!.listPrice : 0,
                                          })));
                            },
                      icon: const Icon(Icons.request_quote),
                      label: const Text('Teklif hazırla'))),
            ]),
          ], icon: Icons.handshake),
        ] else
          const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Hesaplamak için hafriyat miktarını (m³ veya ton) girin.', textAlign: TextAlign.center)),
        const SizedBox(height: 40),
      ]),
    );
  }
}
