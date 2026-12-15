import 'dart:convert';

import 'format.dart';

/// Genel kayıt: her modülün verisi `data` haritasında JSON olarak tutulur.
class Rec {
  int? id;
  String type;
  Map<String, dynamic> data;
  DateTime created;
  DateTime updated;

  Rec({this.id, required this.type, Map<String, dynamic>? data, DateTime? created, DateTime? updated})
      : data = data ?? <String, dynamic>{},
        created = created ?? DateTime.now(),
        updated = updated ?? DateTime.now();

  dynamic operator [](String k) => data[k];
  void operator []=(String k, dynamic v) => data[k] = v;

  double n(String k) => toD(data[k]);
  String s(String k) => data[k]?.toString() ?? '';
  bool b(String k) {
    final v = data[k];
    if (v is bool) return v;
    return v == 'true' || v == 1;
  }

  DateTime? d(String k) => parseDate(data[k]);

  /// Kaydın ana tarihi (tarih alanı yoksa oluşturma tarihi)
  DateTime get date => d('tarih') ?? created;

  Map<String, dynamic> toRow() => {
        if (id != null) 'id': id,
        'tur': type,
        'veri': jsonEncode(data),
        'olusturma': created.toIso8601String(),
        'guncelleme': updated.toIso8601String(),
      };

  factory Rec.fromRow(Map<String, dynamic> r) => Rec(
        id: r['id'] as int?,
        type: r['tur'] as String,
        data: Map<String, dynamic>.from(jsonDecode(r['veri'] as String) as Map),
        created: DateTime.tryParse(r['olusturma']?.toString() ?? '') ?? DateTime.now(),
        updated: DateTime.tryParse(r['guncelleme']?.toString() ?? '') ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tur': type,
        'veri': data,
        'olusturma': created.toIso8601String(),
        'guncelleme': updated.toIso8601String(),
      };

  factory Rec.fromJson(Map<String, dynamic> j) => Rec(
        id: j['id'] as int?,
        type: j['tur'].toString(),
        data: Map<String, dynamic>.from((j['veri'] ?? {}) as Map),
        created: DateTime.tryParse(j['olusturma']?.toString() ?? '') ?? DateTime.now(),
        updated: DateTime.tryParse(j['guncelleme']?.toString() ?? '') ?? DateTime.now(),
      );

  Rec copy() => Rec(
        type: type,
        data: Map<String, dynamic>.from(jsonDecode(jsonEncode(data)) as Map),
      );
}

/// Kayıt türleri
class T {
  static const makine = 'makine';
  static const musteri = 'musteri';
  static const isKaydi = 'is';
  static const yakit = 'yakit';
  static const personel = 'personel';
  static const personelOdeme = 'personel_odeme';
  static const bakim = 'bakim';
  static const kasa = 'kasa';
  static const alacakBorc = 'alacak_borc';
  static const teklif = 'teklif';
  static const hesapGecmisi = 'hesap_gecmisi';
  static const maliyetKaydi = 'maliyet_kaydi';
  static const mazotFiyat = 'mazot_fiyat';
  static const hafriyat = 'hafriyat';
}

/// Makine türleri
const Map<String, String> machineTypes = {
  'kazici_yukleyici': 'Kazıcı yükleyici (kepçe)',
  'ekskavator': 'Ekskavatör',
  'loder': 'Loder',
  'mini_ekskavator': 'Mini ekskavatör',
  'bobcat': 'Bobcat',
  'greyder': 'Greyder',
  'dozer': 'Dozer',
  'silindir': 'Silindir',
  'traktor': 'Traktör',
  'kamyon': 'Kamyon',
  'tir': 'Tır',
  'diger': 'Diğer makine',
};

bool isTruckType(String? t) => t == 'kamyon' || t == 'tir';

bool isLoaderType(String? t) =>
    t == 'kazici_yukleyici' || t == 'loder' || t == 'ekskavator' || t == 'mini_ekskavator' || t == 'bobcat';
