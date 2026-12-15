import 'package:flutter/material.dart';

import '../../core/calc/depreciation.dart';
import '../../core/calc/calc_util.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import 'machines.dart';

/// Bağımsız amortisman ve değer kaybı hesabı
class DepreciationScreen extends StatefulWidget {
  const DepreciationScreen({super.key});
  @override
  State<DepreciationScreen> createState() => _DepreciationScreenState();
}

class _DepreciationScreenState extends State<DepreciationScreen> {
  final Map<String, dynamic> data = {'amortisman_yontem': 'saat', 'amortisman_baz': 'piyasa'};

  static final List<FieldDef> _fields = [
    const FieldDef('amortisman_yontem', 'Amortisman yöntemi', FT.select, options: ['saat', 'km', 'yil', 'sabit']),
    const FieldDef('amortisman_baz', 'Amortisman esası', FT.select, options: ['piyasa', 'satin']),
    const FieldDef('satin_alma', 'Satın alma bedeli', FT.money),
    const FieldDef('piyasa_degeri', 'Güncel piyasa değeri', FT.money),
    const FieldDef('satis_degeri', 'Tahmini satış değeri (ömür sonu)', FT.money),
    FieldDef('ekonomik_omur_saat', 'Ekonomik ömür (toplam saat)', FT.number,
        unit: 'saat', visibleIf: (d) => d['amortisman_yontem'] == 'saat'),
    FieldDef('guncel_saat', 'Güncel çalışma saati', FT.number, unit: 'saat', visibleIf: (d) => d['amortisman_yontem'] == 'saat'),
    FieldDef('aylik_saat', 'Aylık çalışma saati', FT.number, unit: 'saat', visibleIf: (d) => d['amortisman_yontem'] == 'saat'),
    FieldDef('ekonomik_omur_km', 'Ekonomik ömür (toplam km)', FT.number, unit: 'km', visibleIf: (d) => d['amortisman_yontem'] == 'km'),
    FieldDef('guncel_km', 'Güncel kilometre', FT.number, unit: 'km', visibleIf: (d) => d['amortisman_yontem'] == 'km'),
    FieldDef('aylik_km', 'Aylık kilometre', FT.number, unit: 'km', visibleIf: (d) => d['amortisman_yontem'] == 'km'),
    FieldDef('ekonomik_omur_yil', 'Ekonomik ömür (yıl)', FT.number, unit: 'yıl', visibleIf: (d) => d['amortisman_yontem'] == 'yil'),
    FieldDef('yas', 'Makine yaşı (kullanılan yıl)', FT.number, unit: 'yıl', visibleIf: (d) => d['amortisman_yontem'] == 'yil'),
    FieldDef('sabit_oran', 'Yıllık sabit değer kaybı oranı', FT.percent, visibleIf: (d) => d['amortisman_yontem'] == 'sabit'),
  ];

  @override
  Widget build(BuildContext context) {
    final w = Warnings();
    final dep = calcDepreciation(DepInput(
      method: depMethodFrom(data['amortisman_yontem']?.toString()),
      useMarketValue: data['amortisman_baz'] != 'satin',
      purchasePrice: readNum(data, 'satin_alma', 'Satın alma bedeli', w),
      marketValue: readNum(data, 'piyasa_degeri', 'Piyasa değeri', w),
      salvageValue: readNum(data, 'satis_degeri', 'Satış değeri', w),
      lifeHours: readNum(data, 'ekonomik_omur_saat', 'Ekonomik ömür', w),
      usedHours: readNum(data, 'guncel_saat', 'Güncel saat', w),
      lifeKm: readNum(data, 'ekonomik_omur_km', 'Ekonomik ömür', w),
      usedKm: readNum(data, 'guncel_km', 'Güncel km', w),
      lifeYears: readNum(data, 'ekonomik_omur_yil', 'Ekonomik ömür', w),
      ageYears: readNum(data, 'yas', 'Yaş', w),
      fixedRatePct: readNum(data, 'sabit_oran', 'Oran', w),
      monthlyHours: readNum(data, 'aylik_saat', 'Aylık saat', w),
      monthlyKm: readNum(data, 'aylik_km', 'Aylık km', w),
    ));
    final warnings = [...w.items, ...dep.warnings];
    return Scaffold(
      appBar: AppBar(title: const Text('Amortisman hesaplama')),
      body: ListView(children: [
        Section('Giriş', [FormFields(_fields, data, () => setState(() {}))], icon: Icons.edit_note),
        WarnBox(warnings),
        if (dep.baseValue > 0) ...[
          DepSection(dep),
          Section('Aylık eşdeğer', [
            ResultRow('Aylık amortisman', fmtTL(dep.monthlyEquivalent(readNum(data, 'aylik_saat', '', Warnings()), readNum(data, 'aylik_km', '', Warnings()))), big: true),
          ], icon: Icons.calendar_month),
        ],
        const SizedBox(height: 30),
      ]),
    );
  }
}
