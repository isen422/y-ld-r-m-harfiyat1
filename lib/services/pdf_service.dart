import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/calc/quote_calc.dart';
import '../core/db.dart';
import '../core/entities.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/settings.dart';

const PdfColor _yellow = PdfColor.fromInt(0xFFFFC107);
const PdfColor _dark = PdfColor.fromInt(0xFF1E1E1E);

class PdfService {
  static pw.Font? _regular;
  static pw.Font? _bold;

  static Future<pw.ThemeData> _theme() async {
    _regular ??= pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans.ttf'));
    _bold ??= pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf'));
    return pw.ThemeData.withFont(base: _regular!, bold: _bold!);
  }

  static Future<pw.ImageProvider?> _logo() async {
    try {
      final path = S.str('logo_yolu');
      if (path.isNotEmpty && File(path).existsSync()) {
        return pw.MemoryImage(await File(path).readAsBytes());
      }
      final data = await rootBundle.load('assets/images/logo.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  static pw.Widget _header(pw.ImageProvider? logo, String title, String subtitle) {
    return pw.Container(
      color: _dark,
      padding: const pw.EdgeInsets.all(14),
      child: pw.Row(children: [
        if (logo != null) pw.Container(width: 48, height: 48, child: pw.Image(logo)),
        if (logo != null) pw.SizedBox(width: 12),
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(S.companyName.toUpperCase(),
                style: pw.TextStyle(color: _yellow, fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.Text(subtitle, style: const pw.TextStyle(color: PdfColors.white, fontSize: 9)),
          ]),
        ),
        pw.Text(title, style: pw.TextStyle(color: PdfColors.white, fontSize: 16, fontWeight: pw.FontWeight.bold)),
      ]),
    );
  }

  static String _companyLine() {
    final parts = <String>[
      if (S.str('firma_adres').isNotEmpty) S.str('firma_adres'),
      if (S.str('firma_tel').isNotEmpty) 'Tel: ${S.str('firma_tel')}',
      if (S.str('firma_eposta').isNotEmpty) S.str('firma_eposta'),
      if (S.str('firma_vergi').isNotEmpty) 'V.D./No: ${S.str('firma_vergi')}',
    ];
    return parts.join(' · ');
  }

  /// Müşteriye giden teklif PDF'i. İşletmenin maliyeti ve kâr oranı ASLA yer almaz.
  static Future<Uint8List> quotePdf(Rec q) async {
    final theme = await _theme();
    final logo = await _logo();
    final t = quoteTotals(q.data);
    final cust = Db.I.byIdStr(q.s('musteri_id'));
    final doc = pw.Document(theme: theme);
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      header: (c) => _header(logo, 'FİYAT TEKLİFİ', _companyLine()),
      build: (c) => [
        pw.SizedBox(height: 14),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
              child: pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey500)),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('MÜŞTERİ', style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700, fontWeight: pw.FontWeight.bold)),
              pw.Text(cust?.s('ad') ?? '-', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
              if ((cust?.s('adres') ?? '').isNotEmpty) pw.Text(cust!.s('adres'), style: const pw.TextStyle(fontSize: 9)),
              if ((cust?.s('telefon') ?? '').isNotEmpty) pw.Text('Tel: ${cust!.s('telefon')}', style: const pw.TextStyle(fontSize: 9)),
              if ((cust?.s('vergi') ?? '').isNotEmpty) pw.Text('V.D./No: ${cust!.s('vergi')}', style: const pw.TextStyle(fontSize: 9)),
            ]),
          )),
          pw.SizedBox(width: 12),
          pw.Container(
            width: 190,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey500)),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('Teklif No: ${q.s('no')}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
              pw.Text('Tarih: ${fmtDate(q.d('tarih') ?? q.created)}', style: const pw.TextStyle(fontSize: 10)),
              pw.Text('Geçerlilik: ${hasValue(q['gecerlilik']) ? fmtNum(q.n('gecerlilik'), decimals: 0) : '15'} gün',
                  style: const pw.TextStyle(fontSize: 10)),
            ]),
          ),
        ]),
        if (q.s('aciklama').isNotEmpty) ...[
          pw.SizedBox(height: 12),
          pw.Text('İşin açıklaması', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          pw.Text(q.s('aciklama'), style: const pw.TextStyle(fontSize: 10)),
        ],
        pw.SizedBox(height: 14),
        pw.TableHelper.fromTextArray(
          headers: ['#', 'Açıklama', 'Miktar', 'Birim', 'Birim fiyat', 'Toplam'],
          data: [
            for (var i = 0; i < t.lines.length; i++)
              [
                '${i + 1}',
                t.lines[i].name,
                fmtNum(t.lines[i].qty),
                t.lines[i].unit,
                fmtTL(t.lines[i].price),
                fmtTL(t.lines[i].total),
              ]
          ],
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.black),
          headerDecoration: const pw.BoxDecoration(color: _yellow),
          cellStyle: const pw.TextStyle(fontSize: 9),
          cellAlignments: {
            0: pw.Alignment.center,
            2: pw.Alignment.centerRight,
            4: pw.Alignment.centerRight,
            5: pw.Alignment.centerRight,
          },
          columnWidths: {
            0: const pw.FixedColumnWidth(24),
            1: const pw.FlexColumnWidth(4),
            2: const pw.FixedColumnWidth(55),
            3: const pw.FixedColumnWidth(40),
            4: const pw.FixedColumnWidth(80),
            5: const pw.FixedColumnWidth(85),
          },
        ),
        pw.SizedBox(height: 10),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Container(
            width: 230,
            child: pw.Column(children: [
              _tot('Ara toplam', fmtTL(t.subtotal)),
              if (t.discount > 0) _tot('İskonto (%${fmtNum(t.discountRate)})', '-${fmtTL(t.discount)}'),
              if (t.discount > 0) _tot('İskontolu tutar', fmtTL(t.net)),
              _tot('KDV (%${fmtNum(t.vatRate)})', fmtTL(t.vat)),
              pw.Divider(),
              _tot('GENEL TOPLAM', fmtTL(t.total), bold: true),
            ]),
          ),
        ),
        pw.SizedBox(height: 16),
        pw.Text('Ödeme şartları', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        pw.Text(q.s('odeme').isEmpty ? 'Belirtilmedi' : q.s('odeme'), style: const pw.TextStyle(fontSize: 10)),
        if (q.s('notlar').isNotEmpty) ...[
          pw.SizedBox(height: 8),
          pw.Text('Notlar', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          pw.Text(q.s('notlar'), style: const pw.TextStyle(fontSize: 10)),
        ],
        pw.SizedBox(height: 30),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Column(children: [
            pw.Text(S.companyName, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 28),
            pw.Container(width: 130, height: 0.5, color: PdfColors.grey700),
            pw.Text('Kaşe / İmza', style: const pw.TextStyle(fontSize: 8)),
          ]),
          pw.Column(children: [
            pw.Text('Müşteri onayı', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 28),
            pw.Container(width: 130, height: 0.5, color: PdfColors.grey700),
            pw.Text('Kaşe / İmza', style: const pw.TextStyle(fontSize: 8)),
          ]),
        ]),
      ],
    ));
    return doc.save();
  }

  static pw.Widget _tot(String a, String b, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(a, style: pw.TextStyle(fontSize: bold ? 11 : 10, fontWeight: bold ? pw.FontWeight.bold : null)),
          pw.Text(b, style: pw.TextStyle(fontSize: bold ? 12 : 10, fontWeight: bold ? pw.FontWeight.bold : null)),
        ]),
      );

  /// Genel rapor PDF'i: başlık + bölümler (her bölüm satır listesi veya tablo)
  static Future<Uint8List> reportPdf(String title, List<ReportBlock> blocks) async {
    final theme = await _theme();
    final logo = await _logo();
    final doc = pw.Document(theme: theme);
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      header: (c) => _header(logo, title, 'Oluşturulma: ${fmtDateTime(DateTime.now())}'),
      footer: (c) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Sayfa ${c.pageNumber}/${c.pagesCount}', style: const pw.TextStyle(fontSize: 8))),
      build: (c) => [
        for (final b in blocks) ...[
          pw.SizedBox(height: 12),
          pw.Text(b.title, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          if (b.headers != null)
            pw.TableHelper.fromTextArray(
              headers: b.headers,
              data: b.rows,
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
              headerDecoration: const pw.BoxDecoration(color: _yellow),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellAlignment: pw.Alignment.centerLeft,
            )
          else
            pw.Column(children: [
              for (final r in b.rows)
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                    pw.Expanded(child: pw.Text(r[0], style: const pw.TextStyle(fontSize: 10))),
                    pw.Text(r[1], style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  ]),
                ),
            ]),
        ],
      ],
    ));
    return doc.save();
  }
}

class ReportBlock {
  final String title;
  final List<String>? headers; // null ise iki sütunlu etiket-değer listesi
  final List<List<String>> rows;
  const ReportBlock(this.title, this.rows, {this.headers});
}
