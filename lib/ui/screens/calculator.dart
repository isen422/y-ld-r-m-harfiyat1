import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/calc/calculator_tools.dart' as ct;
import '../../core/calc/pricing.dart';
import '../../core/db.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/settings.dart';
import '../widgets/common.dart';

Future<void> _saveHistory(String title, String result) async {
  await Db.I.save(Rec(type: T.hesapGecmisi, data: {
    'baslik': title,
    'sonuc': result,
    'tarih': DateTime.now().toIso8601String(),
  }));
}

class CalculatorScreen extends StatelessWidget {
  const CalculatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Genel hesap makinesi'),
          bottom: const TabBar(isScrollable: true, tabs: [
            Tab(text: 'Hesap makinesi'),
            Tab(text: 'Yüzde / KDV / Kâr'),
            Tab(text: 'Alan ve hacim'),
            Tab(text: 'Kazı / dolgu'),
            Tab(text: 'Dönüşümler'),
            Tab(text: 'Geçmiş'),
          ]),
        ),
        body: const TabBarView(children: [
          _Keypad(),
          _PercentTab(),
          _AreaTab(),
          _ExcavTab(),
          _ConvertTab(),
          _HistoryTab(),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- tuş takımı

class _Keypad extends StatefulWidget {
  const _Keypad();
  @override
  State<_Keypad> createState() => _KeypadState();
}

class _KeypadState extends State<_Keypad> {
  String expr = '';
  String result = '';

  void _press(String k) {
    setState(() {
      if (k == 'C') {
        expr = '';
        result = '';
      } else if (k == '⌫') {
        if (expr.isNotEmpty) expr = expr.substring(0, expr.length - 1);
        _live();
      } else if (k == '=') {
        try {
          final v = ct.ExprEval.eval(expr);
          result = fmtNum(v, decimals: 6).replaceAll(RegExp(r',?0+$'), '');
          if (expr.isNotEmpty) _saveHistory(expr, result);
          expr = result.replaceAll('.', '');
        } on FormatException catch (e) {
          result = 'Hata: ${e.message}';
        }
      } else {
        expr += k;
        _live();
      }
    });
  }

  void _live() {
    try {
      if (expr.isEmpty) {
        result = '';
      } else {
        final v = ct.ExprEval.eval(expr);
        result = fmtNum(v, decimals: 6).replaceAll(RegExp(r',?0+$'), '');
      }
    } catch (_) {
      result = '';
    }
  }

  @override
  Widget build(BuildContext context) {
    const keys = [
      ['C', '(', ')', '÷'],
      ['7', '8', '9', '×'],
      ['4', '5', '6', '−'],
      ['1', '2', '3', '+'],
      ['0', ',', '%', '⌫'],
    ];
    return Column(children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(expr.isEmpty ? '0' : expr, style: const TextStyle(fontSize: 26), maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 6),
          Text(result.isEmpty ? ' ' : '= $result',
              style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: Theme.of(context).colorScheme.primary)),
        ]),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(children: [
            for (final row in keys)
              Expanded(
                child: Row(children: [
                  for (final k in row)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: '÷×−+'.contains(k) ? kYellowDark : (k == 'C' ? Colors.red.shade700 : Theme.of(context).colorScheme.surfaceContainerHighest),
                            foregroundColor: '÷×−+'.contains(k) ? Colors.black : (k == 'C' ? Colors.white : Theme.of(context).colorScheme.onSurface),
                          ),
                          onPressed: () => _press(k),
                          child: Text(k, style: const TextStyle(fontSize: 26)),
                        ),
                      ),
                    ),
                ]),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: () => _press('='), child: const Text('=', style: TextStyle(fontSize: 30))),
                ),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}

const Color kYellowDark = Color(0xFFFFC107);

// ---------------------------------------------------------------- araç sekmesi

typedef _Compute = List<MapEntry<String, String>> Function(List<double> v);

class _ToolBox extends StatefulWidget {
  final String title;
  final List<String> labels;
  final List<String?> suffixes;
  final _Compute compute;
  const _ToolBox(this.title, this.labels, this.suffixes, this.compute);

  @override
  State<_ToolBox> createState() => _ToolBoxState();
}

class _ToolBoxState extends State<_ToolBox> {
  late final List<TextEditingController> cs = [for (final _ in widget.labels) TextEditingController()];

  @override
  void dispose() {
    for (final c in cs) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filled = cs.every((c) => c.text.trim().isNotEmpty);
    final vals = [for (final c in cs) parseNum(c.text) ?? 0];
    final invalid = cs.any((c) => c.text.trim().isNotEmpty && parseNum(c.text) == null);
    List<MapEntry<String, String>> out = [];
    if (filled && !invalid) {
      try {
        out = widget.compute(vals);
      } catch (_) {
        out = [const MapEntry('Hata', 'Hesaplanamadı')];
      }
    }
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          for (var i = 0; i < cs.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TextField(
                controller: cs[i],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: InputDecoration(labelText: widget.labels[i], suffixText: widget.suffixes[i]),
                onChanged: (_) => setState(() {}),
              ),
            ),
          if (invalid) const Text('Geçersiz sayı girildi.', style: TextStyle(color: Colors.red)),
          for (final o in out) ResultRow(o.key, o.value, big: true),
          if (out.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                  onPressed: () async {
                    await _saveHistory(widget.title, out.map((e) => '${e.key}: ${e.value}').join(' | '));
                    if (context.mounted) snack(context, 'Geçmişe kaydedildi.');
                  },
                  icon: const Icon(Icons.history),
                  label: const Text('Geçmişe kaydet')),
            ),
        ]),
      ),
    );
  }
}

String _n(double v) => fmtNum(v, decimals: 4).replaceAll(RegExp(r',?0+$'), '');

class _PercentTab extends StatelessWidget {
  const _PercentTab();
  @override
  Widget build(BuildContext context) {
    return ListView(children: [
      _ToolBox('Yüzde hesaplama (sayının %x\'i)', ['Sayı', 'Yüzde'], [null, '%'],
          (v) => [MapEntry('Sonuç', _n(ct.percentOf(v[0], v[1])))]),
      _ToolBox('A, B\'nin yüzde kaçı?', ['A', 'B'], [null, null], (v) {
        if (v[1] == 0) return [const MapEntry('Hata', 'B sıfır olamaz')];
        return [MapEntry('Yüzde', '%${_n(ct.whatPercent(v[0], v[1]))}')];
      }),
      _ToolBox('KDV ekle', ['KDV hariç tutar', 'KDV oranı'], ['TL', '%'], (v) => [
            MapEntry('KDV', fmtTL(v[0] * v[1] / 100)),
            MapEntry('KDV dahil', fmtTL(addVat(v[0], v[1]))),
          ]),
      _ToolBox('KDV çıkar', ['KDV dahil tutar', 'KDV oranı'], ['TL', '%'], (v) {
        final net = removeVat(v[0], v[1]);
        return [MapEntry('KDV hariç', fmtTL(net)), MapEntry('KDV', fmtTL(v[0] - net))];
      }),
      _ToolBox('İskonto hesaplama', ['Fiyat', 'İskonto'], ['TL', '%'], (v) => [
            MapEntry('İskonto tutarı', fmtTL(v[0] * v[1] / 100)),
            MapEntry('İskontolu fiyat', fmtTL(ct.discounted(v[0], v[1]))),
          ]),
      _ToolBox('Kâr hesaplama (maliyet üzerine)', ['Maliyet', 'Kâr oranı'], ['TL', '%'], (v) => [
            MapEntry('Satış fiyatı', fmtTL(priceFromCost(v[0], v[1], ProfitMode.markup))),
            MapEntry('Kâr', fmtTL(v[0] * v[1] / 100)),
          ]),
      _ToolBox('Kâr marjı (satış üzerinden)', ['Maliyet', 'Kâr marjı'], ['TL', '%'], (v) {
        final p = priceFromCost(v[0], v[1], ProfitMode.margin);
        if (p == null) return [const MapEntry('Hata', 'Marj %100\'den küçük olmalı')];
        return [MapEntry('Satış fiyatı', fmtTL(p)), MapEntry('Kâr', fmtTL(p - v[0]))];
      }),
      const SizedBox(height: 30),
    ]);
  }
}

class _AreaTab extends StatelessWidget {
  const _AreaTab();
  @override
  Widget build(BuildContext context) {
    return ListView(children: [
      _ToolBox('Metrekare hesaplama', ['Uzunluk', 'Genişlik'], ['m', 'm'], (v) => [MapEntry('Alan', '${_n(ct.area(v[0], v[1]))} m²')]),
      _ToolBox('Metreküp hesaplama', ['Uzunluk', 'Genişlik', 'Yükseklik / derinlik'], ['m', 'm', 'm'],
          (v) => [MapEntry('Hacim', '${_n(ct.volume(v[0], v[1], v[2]))} m³')]),
      _ToolBox('Ton hesaplama (hacimden)', ['Hacim', 'Yoğunluk'], ['m³', 'ton/m³'],
          (v) => [MapEntry('Ağırlık', '${_n(ct.tonsFromM3(v[0], v[1]))} ton')]),
      const SizedBox(height: 30),
    ]);
  }
}

class _ExcavTab extends StatelessWidget {
  const _ExcavTab();
  @override
  Widget build(BuildContext context) {
    return ListView(children: [
      _ToolBox('Temel kazı hacmi', ['Taban uzunluğu', 'Taban genişliği', 'Derinlik', 'Şev oranı (yatay/dikey, 0 = dik)', 'Kabarma payı'],
          ['m', 'm', 'm', null, '%'], (v) {
        final e = ct.excavationVolume(length: v[0], width: v[1], depth: v[2], slopeRatio: v[3], swellPct: v[4]);
        return [
          MapEntry('Yerinde (sıkı) hacim', '${_n(e.bankM3)} m³'),
          MapEntry('Kabarmış (nakledilecek) hacim', '${_n(e.looseM3)} m³'),
        ];
      }),
      _ToolBox('Dolgu hacmi', ['Sıkıştırılmış dolgu hacmi', 'Sıkışma payı'], ['m³', '%'], (v) {
        if (v[1] >= 100) return [const MapEntry('Hata', 'Pay %100\'den küçük olmalı')];
        return [MapEntry('Gereken gevşek malzeme', '${_n(ct.fillLooseVolume(v[0], v[1]))} m³')];
      }),
      const SizedBox(height: 30),
    ]);
  }
}

class _ConvertTab extends StatelessWidget {
  const _ConvertTab();
  @override
  Widget build(BuildContext context) {
    return ListView(children: [
      _ToolBox('Metreküp → ton', ['Hacim', 'Malzeme yoğunluğu'], ['m³', 'ton/m³'],
          (v) => [MapEntry('Ton', _n(ct.tonsFromM3(v[0], v[1])))]),
      _ToolBox('Ton → metreküp', ['Ağırlık', 'Malzeme yoğunluğu'], ['ton', 'ton/m³'], (v) {
        if (v[1] == 0) return [const MapEntry('Hata', 'Yoğunluk sıfır olamaz')];
        return [MapEntry('Metreküp', _n(ct.m3FromTons(v[0], v[1])))];
      }),
      _ToolBox('Kamyon kapasitesine göre sefer sayısı', ['Toplam miktar', 'Kamyon kapasitesi'], ['ton / m³', 'ton / m³'], (v) {
        if (v[1] <= 0) return [const MapEntry('Hata', 'Kapasite sıfırdan büyük olmalı')];
        return [MapEntry('Sefer sayısı', '${ct.tripsNeeded(v[0], v[1])}')];
      }),
      _ToolBox('Saat → dakika', ['Saat'], ['saat'], (v) => [MapEntry('Dakika', _n(ct.hoursToMinutes(v[0])))]),
      _ToolBox('Dakika → saat', ['Dakika'], ['dk'], (v) => [MapEntry('Saat', _n(ct.minutesToHours(v[0]))), MapEntry('Süre', fmtHours(v[0] / 60))]),
      const SizedBox(height: 30),
    ]);
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab();
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Db.I.changes,
      builder: (_, __, ___) {
        final l = Db.I.list(T.hesapGecmisi).toList().reversed.toList();
        if (l.isEmpty) return const Center(child: Text('Hesaplama geçmişi boş.'));
        return ListView(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: OutlinedButton.icon(
                onPressed: () async {
                  if (await confirm(context, 'Tüm hesaplama geçmişi silinsin mi?')) {
                    for (final r in l) {
                      await Db.I.delete(r);
                    }
                  }
                },
                icon: const Icon(Icons.delete_sweep),
                label: const Text('Geçmişi temizle')),
          ),
          for (final r in l)
            ListTile(
              title: Text(r.s('baslik')),
              subtitle: Text('${fmtDateTime(DateTime.tryParse(r.s('tarih')))}'),
              trailing: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(r.s('sonuc'), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold))),
              onLongPress: () => Db.I.delete(r),
            ),
        ]);
      },
    );
  }
}
