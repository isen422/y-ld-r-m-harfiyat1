import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yildirim_hafriyat_pro/core/calc/finance.dart';
import 'package:yildirim_hafriyat_pro/core/format.dart';
import 'package:yildirim_hafriyat_pro/core/models.dart';
import 'package:yildirim_hafriyat_pro/services/backup_codec.dart';

void main() {
  group('Türkçe sayı biçimi', () {
    test('para', () {
      expect(fmtTL(1250000.5), '1.250.000,50 TL');
      expect(fmtTL(0), '0,00 TL');
      expect(fmtTL(-1234.5), '-1.234,50 TL');
      expect(fmtNum(999.999, decimals: 2), '1.000,00');
      expect(fmtNum(12, decimals: 0), '12');
    });
    test('giriş çözümleme', () {
      expect(parseNum('1.250.000,50'), 1250000.5);
      expect(parseNum('1250000.50'), 1250000.5);
      expect(parseNum('2.500'), 2500);
      expect(parseNum('8,5'), 8.5);
      expect(parseNum('8.5'), 8.5);
      expect(parseNum(''), isNull);
      expect(parseNum('abc'), isNull);
    });
    test('tarih', () {
      expect(fmtDate(DateTime(2026, 3, 5)), '05.03.2026');
      expect(parseDate('05.03.2026'), DateTime(2026, 3, 5));
    });
  });

  group('Finans', () {
    final p = Period(DateTime(2026, 1, 1), DateTime(2026, 2, 1), 'Ocak');
    final job = Rec(id: 1, type: T.isKaydi, data: {
      'anlasilan_fiyat': 100000,
      'kdv_orani': 20,
      'gerceklesen_maliyet': 70000,
      'durum': 'Tamamlandı',
      'bitis': '2026-01-20',
    });
    final kasa = [
      Rec(type: T.kasa, data: {'tarih': '2026-01-21', 'yon': 'gelir', 'kategori': 'İş tahsilatı', 'tutar': 60000, 'is_id': '1', 'odeme_yontemi': 'Banka'}),
      Rec(type: T.kasa, data: {'tarih': '2026-01-22', 'yon': 'gider', 'kategori': 'Kredi anapara ödemesi', 'tutar': 20000, 'odeme_yontemi': 'Banka'}),
      Rec(type: T.kasa, data: {'tarih': '2026-01-22', 'yon': 'gider', 'kategori': 'Kredi faizi', 'tutar': 5000, 'odeme_yontemi': 'Banka'}),
    ];
    final fuel = [
      Rec(type: T.yakit, data: {'tarih': '2026-01-05', 'kayit_turu': fuelTankIn, 'litre': 1000, 'fiyat': 50}),
      Rec(type: T.yakit, data: {'tarih': '2026-01-06', 'kayit_turu': fuelTankOut, 'litre': 200, 'fiyat': 50, 'makine_id': '7'}),
    ];

    test('depodan araca verilen yakıt ikinci kez gider sayılmaz', () {
      final s = cashSummary(p: p, kasa: kasa, fuel: fuel, maint: [], staffPayments: []);
      expect(s.expenseByCat['Mazot'], 50000);
      expect(s.income, 60000);
      expect(s.expense, 75000);
      expect(s.operatingExpense, 55000); // anapara gider değil
    });
    test('kâr-zarar: KDV ve kredi anapara dahil edilmez', () {
      final pl = profitLoss(p: p, jobs: [job], kasa: kasa, fuel: fuel, maint: [], staffPayments: []);
      expect(pl.jobRevenue, 100000);
      expect(pl.otherRevenue, 0);
      expect(pl.totalExpense, 55000);
      expect(pl.profit, 45000);
    });
    test('alacak: KDV dahil bedel − tahsilat', () {
      expect(jobRemaining(job, kasa), closeTo(60000, 1e-9));
      expect(jobProfit(job), 30000);
    });
    test('personel kalan maaş', () {
      final st = Rec(id: 3, type: T.personel, data: {'maas': 50000, 'prim': 5000});
      final pays = [
        Rec(type: T.personelOdeme, data: {'personel_id': '3', 'donem': '2026-01', 'odeme_turu': 'Avans', 'tutar': 10000}),
        Rec(type: T.personelOdeme, data: {'personel_id': '3', 'donem': '2026-01', 'odeme_turu': 'Maaş', 'tutar': 30000}),
      ];
      expect(staffMonth(st, pays, '2026-01').remaining, 15000);
    });
  });

  group('Yedekleme', () {
    test('JSON yedek → geri yükleme aynı kayıtları verir', () {
      final recs = [
        Rec(id: 5, type: T.musteri, data: {'ad': 'Şükrü Öztürk', 'telefon': '0555'}),
        Rec(id: 6, type: T.makine, data: {
          'ad': 'JCB',
          'bakim_kalemleri': [
            {'ad': 'Yağ', 'tutar': 100, 'periyot': 250, 'birim': 'saat'}
          ]
        }),
      ];
      final settings = {'mazot_fiyati': '50', 'firma_adi': 'Yıldırım Hafriyat'};
      final text = encodeBackup(recs, settings);
      final decoded = decodeBackup(text);
      expect(decoded.records.length, 2);
      expect(decoded.records[0].data['ad'], 'Şükrü Öztürk');
      expect((decoded.records[1].data['bakim_kalemleri'] as List).length, 1);
      expect(decoded.settings['firma_adi'], 'Yıldırım Hafriyat');
      expect(jsonDecode(text)['uygulama'], 'YILDIRIM HAFRİYAT PRO');
    });
    test('hatalı yedek dosyası reddedilir', () {
      expect(() => decodeBackup('{"x":1}'), throwsFormatException);
      expect(() => decodeBackup('bozuk'), throwsFormatException);
    });
  });
}
