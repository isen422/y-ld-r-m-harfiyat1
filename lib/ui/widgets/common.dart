import 'package:flutter/material.dart';

import '../../core/entities.dart';
import '../../core/format.dart';
import '../theme.dart';

void snack(BuildContext c, String msg) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Future<bool> confirm(BuildContext c, String msg, {String yes = 'Sil'}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: const Text('Onay'),
      content: Text(msg),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
      ],
    ),
  );
  return r ?? false;
}

/// Sayıyı düzenlenebilir ham metne çevirir (binlik ayırıcısız, virgüllü).
String rawNum(dynamic v) {
  if (v == null) return '';
  if (v is String) return v;
  if (v is num) {
    if (v == v.roundToDouble() && v.abs() < 1e15) return v.toInt().toString();
    return v.toString().replaceAll('.', ',');
  }
  return v.toString();
}

class Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final IconData? icon;
  const Section(this.title, this.children, {super.key, this.icon});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (icon != null) Icon(icon, size: 20, color: kYellow),
            if (icon != null) const SizedBox(width: 8),
            Expanded(
                child: Text(title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          ]),
          const SizedBox(height: 10),
          ...children,
        ]),
      ),
    );
  }
}

class ResultRow extends StatelessWidget {
  final String label;
  final String value;
  final bool big;
  final Color? color;
  final String? note;
  const ResultRow(this.label, this.value, {super.key, this.big = false, this.color, this.note});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: big ? 6 : 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            flex: 5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: big ? 15 : 13.5, fontWeight: big ? FontWeight.bold : null)),
              if (note != null)
                Text(note!, style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
            ])),
        const SizedBox(width: 8),
        Expanded(
            flex: 5,
            child: Text(value,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: big ? 22 : 15,
                    fontWeight: FontWeight.bold,
                    color: color))),
      ]),
    );
  }
}

class WarnBox extends StatelessWidget {
  final List<String> items;
  const WarnBox(this.items, {super.key});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Card(
      color: const Color(0xFFFFF3CD),
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.warning_amber, color: Color(0xFF8A6500)),
            SizedBox(width: 8),
            Text('Eksik / hatalı bilgi uyarıları',
                style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF5C4300))),
          ]),
          const SizedBox(height: 6),
          for (final w in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text('• $w', style: const TextStyle(color: Color(0xFF5C4300), fontSize: 13)),
            ),
        ]),
      ),
    );
  }
}

/// Büyük özet kutusu (ana ekran ve sonuç ekranlarında)
class BigStat extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final IconData? icon;
  const BigStat(this.label, this.value, {super.key, this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (icon != null) Icon(icon, size: 16, color: color ?? kYellow),
          if (icon != null) const SizedBox(width: 4),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
        ]),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
        ),
      ]),
    );
  }
}

Color plColor(double v) => v >= 0 ? profitColor : lossColor;

/// Tablo satırlarından basit döküm tablosu
class DataTable2 extends StatelessWidget {
  final List<String> headers;
  final List<List<String>> rows;
  const DataTable2(this.headers, this.rows, {super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 18,
        headingRowHeight: 38,
        dataRowMinHeight: 34,
        dataRowMaxHeight: 40,
        columns: [for (final h in headers) DataColumn(label: Text(h, style: const TextStyle(fontWeight: FontWeight.bold)))],
        rows: [
          for (final r in rows) DataRow(cells: [for (final c in r) DataCell(Text(c))])
        ],
      ),
    );
  }
}

/// Basit yatay çubuk grafik (kâr yeşil, zarar kırmızı)
class BarChartH extends StatelessWidget {
  final List<MapEntry<String, double>> data;
  final bool signColors;
  const BarChartH(this.data, {super.key, this.signColors = true});

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const Padding(padding: EdgeInsets.all(8), child: Text('Gösterilecek veri yok.'));
    var maxAbs = 0.0;
    for (final e in data) {
      if (e.value.abs() > maxAbs) maxAbs = e.value.abs();
    }
    if (maxAbs == 0) maxAbs = 1;
    return Column(children: [
      for (final e in data)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(e.key, style: const TextStyle(fontSize: 12.5), overflow: TextOverflow.ellipsis)),
              Text(fmtTL(e.value),
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                      color: signColors ? plColor(e.value) : null)),
            ]),
            const SizedBox(height: 3),
            LayoutBuilder(builder: (ctx, c) {
              final w = c.maxWidth * (e.value.abs() / maxAbs);
              return Container(
                height: 14,
                width: w < 3 ? 3 : w,
                decoration: BoxDecoration(
                  color: signColors ? plColor(e.value) : kYellow,
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
          ]),
        ),
    ]);
  }
}

/// Ayırıcı başlık
class Gap extends StatelessWidget {
  final double h;
  const Gap([this.h = 8, Key? key]) : super(key: key);
  @override
  Widget build(BuildContext context) => SizedBox(height: h);
}
