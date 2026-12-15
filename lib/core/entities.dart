import 'package:flutter/material.dart';

import 'calc/finance.dart';
import 'db.dart';
import 'format.dart';
import 'models.dart';
import 'settings.dart';

enum FT { text, multiline, number, money, percent, date, select, ref, multiRef, photos, boolean, phone }

typedef OptionsFn = List<String> Function(Map<String, dynamic> data);
typedef VisibleFn = bool Function(Map<String, dynamic> data);
typedef DefaultFn = dynamic Function();

class FieldDef {
  final String key;
  final String label;
  final FT type;
  final List<String> options;
  final OptionsFn? optionsFn;
  final String? refType;
  final bool required;
  final String? unit;
  final String? hint;
  final DefaultFn? def;
  final VisibleFn? visibleIf;
  final String? group;

  const FieldDef(this.key, this.label, this.type,
      {this.options = const [],
      this.optionsFn,
      this.refType,
      this.required = false,
      this.unit,
      this.hint,
      this.def,
      this.visibleIf,
      this.group});

  List<String> opts(Map<String, dynamic> data) => optionsFn != null ? optionsFn!(data) : options;
}

/// Bir kayıt için listede/ayrıntıda gösterilen hesaplanmış satır
class InfoLine {
  final String label;
  final String value;
  final Color? color;
  const InfoLine(this.label, this.value, {this.color});
}

class EntityDef {
  final String type;
  final String title; // çoğul başlık
  final String singular;
  final IconData icon;
  final List<FieldDef> fields;
  final String Function(Rec r) titleOf;
  final String Function(Rec r)? subtitleOf;
  final List<InfoLine> Function(Rec r)? info;
  final String? trailingKey; // listede sağda gösterilecek para alanı
  final double Function(Rec r)? trailingValue;
  final int Function(Rec a, Rec b)? sort;

  const EntityDef({
    required this.type,
    required this.title,
    required this.singular,
    required this.icon,
    required this.fields,
    required this.titleOf,
    this.subtitleOf,
    this.info,
    this.trailingKey,
    this.trailingValue,
    this.sort,
  });
}

const Color profitColor = Color(0xFF2E7D32);
const Color lossColor = Color(0xFFC62828);
Color pnColor(double v) => v >= 0 ? profitColor : lossColor;

String refName(String? id) {
  final r = Db.I.byIdStr(id);
  if (r == null) return '-';
  final e = entityFor(r.type);
  return e != null ? e.titleOf(r) : (r.s('ad').isNotEmpty ? r.s('ad') : '#${r.id}');
}

String machineName(Rec r) {
  final ad = r.s('ad');
  final plaka = r.s('plaka');
  return plaka.isEmpty ? (ad.isEmpty ? 'Makine #${r.id}' : ad) : '$ad ($plaka)';
}

int _byDateDesc(Rec a, Rec b) => b.date.compareTo(a.date);
String _today() => isoDate(DateTime.now());

// ----------------------------------------------------------------------------

final EntityDef customerDef = EntityDef(
  type: T.musteri,
  title: 'Müşteriler',
  singular: 'Müşteri',
  icon: Icons.people_alt,
  fields: const [
    FieldDef('ad', 'Müşteri adı / unvanı', FT.text, required: true),
    FieldDef('telefon', 'Telefon numarası', FT.phone),
    FieldDef('adres', 'Adres', FT.multiline),
    FieldDef('vergi', 'Vergi dairesi / no', FT.text),
    FieldDef('eposta', 'E-posta', FT.text),
    FieldDef('notlar', 'Notlar', FT.multiline),
  ],
  titleOf: (r) => r.s('ad').isEmpty ? 'Müşteri #${r.id}' : r.s('ad'),
  subtitleOf: (r) => r.s('telefon'),
  info: (r) {
    final jobs = Db.I.list(T.isKaydi).where((j) => j.s('musteri_id') == r.id.toString()).toList();
    final kasa = Db.I.list(T.kasa);
    final total = jobs.fold<double>(0, (a, j) => a + jobGross(j));
    final rem = jobs.fold<double>(0, (a, j) => a + jobRemaining(j, kasa));
    return [
      InfoLine('İş sayısı', '${jobs.length}'),
      InfoLine('Toplam iş bedeli (KDV dahil)', fmtTL(total)),
      InfoLine('Kalan alacak', fmtTL(rem), color: rem > 0 ? lossColor : profitColor),
    ];
  },
  sort: (a, b) => a.s('ad').toLowerCase().compareTo(b.s('ad').toLowerCase()),
);

const List<String> jobStatuses = ['Devam ediyor', 'Tamamlandı', 'İptal'];

final EntityDef jobDef = EntityDef(
  type: T.isKaydi,
  title: 'İşler',
  singular: 'İş',
  icon: Icons.assignment,
  fields: [
    const FieldDef('baslik', 'İşin adı', FT.text, required: true),
    const FieldDef('musteri_id', 'Müşteri', FT.ref, refType: T.musteri),
    const FieldDef('adres', 'İş adresi', FT.multiline),
    FieldDef('baslangic', 'İş başlangıç tarihi', FT.date, def: _today),
    const FieldDef('bitis', 'İş bitiş tarihi', FT.date),
    FieldDef('durum', 'Durum', FT.select, options: jobStatuses, def: () => 'Devam ediyor'),
    const FieldDef('aciklama', 'İşin açıklaması', FT.multiline),
    const FieldDef('araclar', 'Çalışan araçlar', FT.multiRef, refType: T.makine),
    const FieldDef('calisma_saat', 'Çalışma saatleri', FT.number, unit: 'saat'),
    const FieldDef('sefer', 'Sefer sayısı', FT.number),
    const FieldDef('anlasilan_fiyat', 'Anlaşılan fiyat (KDV hariç)', FT.money, group: 'Fiyat ve maliyet'),
    FieldDef('kdv_orani', 'KDV oranı', FT.percent, def: () => S.vatRate),
    const FieldDef('teorik_maliyet', 'Teorik (hesaplanan) maliyet', FT.money),
    const FieldDef('gerceklesen_maliyet', 'Gerçekleşen maliyet', FT.money),
    const FieldDef('odeme_tarihi', 'Ödeme (vade) tarihi', FT.date),
    const FieldDef('fotograflar', 'İşe ait fotoğraflar', FT.photos),
    const FieldDef('notlar', 'Notlar', FT.multiline),
  ],
  titleOf: (r) => r.s('baslik').isEmpty ? 'İş #${r.id}' : r.s('baslik'),
  subtitleOf: (r) {
    final m = refName(r.s('musteri_id'));
    return '${m == '-' ? '' : '$m · '}${r.s('durum')} · ${fmtDate(r.d('baslangic'))}';
  },
  info: (r) {
    final kasa = Db.I.list(T.kasa);
    final rec = jobReceived(r, kasa);
    final rem = jobRemaining(r, kasa);
    final prof = jobProfit(r);
    final lines = <InfoLine>[
      InfoLine('KDV dahil bedel', fmtTL(jobGross(r))),
      InfoLine('Alınan ödeme', fmtTL(rec)),
      InfoLine('Kalan alacak', fmtTL(rem), color: rem > 0 ? lossColor : profitColor),
    ];
    if (r.n('gerceklesen_maliyet') > 0 || r.n('anlasilan_fiyat') > 0) {
      lines.add(InfoLine('İşin net kârı (KDV hariç)', fmtTL(prof), color: pnColor(prof)));
    }
    if (r.n('teorik_maliyet') > 0 && r.n('gerceklesen_maliyet') > 0) {
      final diff = r.n('gerceklesen_maliyet') - r.n('teorik_maliyet');
      lines.add(InfoLine('Gerçekleşen − teorik maliyet', fmtTL(diff), color: diff > 0 ? lossColor : profitColor));
    }
    final araclar = r['araclar'];
    if (araclar is List && araclar.isNotEmpty) {
      lines.add(InfoLine('Araçlar', araclar.map((e) => refName(e.toString())).join(', ')));
    }
    return lines;
  },
  trailingValue: (r) => r.n('anlasilan_fiyat'),
  sort: (a, b) => (b.d('baslangic') ?? b.created).compareTo(a.d('baslangic') ?? a.created),
);

final EntityDef fuelDef = EntityDef(
  type: T.yakit,
  title: 'Yakıt kayıtları',
  singular: 'Yakıt kaydı',
  icon: Icons.local_gas_station,
  fields: [
    FieldDef('tarih', 'Tarih', FT.date, required: true, def: _today),
    FieldDef('kayit_turu', 'Kayıt türü', FT.select, options: fuelKinds, def: () => fuelStation),
    FieldDef('makine_id', 'Araç / makine', FT.ref,
        refType: T.makine, visibleIf: (d) => d['kayit_turu'] != fuelTankIn),
    const FieldDef('litre', 'Alınan mazot', FT.number, unit: 'litre', required: true),
    FieldDef('fiyat', 'Litre fiyatı', FT.money, def: () => S.fuelPrice > 0 ? S.fuelPrice : null),
    FieldDef('sayac_saat', 'Çalışma saati sayacı', FT.number,
        unit: 'saat', visibleIf: (d) => d['kayit_turu'] != fuelTankIn),
    FieldDef('sayac_km', 'Kilometre sayacı', FT.number,
        unit: 'km', visibleIf: (d) => d['kayit_turu'] != fuelTankIn),
    FieldDef('sefer', 'Bu dolumla yapılan sefer', FT.number, visibleIf: (d) => d['kayit_turu'] != fuelTankIn),
    FieldDef('odeme_yontemi', 'Ödeme yöntemi', FT.select,
        options: paymentMethods, def: () => 'Nakit', visibleIf: (d) => d['kayit_turu'] != fuelTankOut),
    const FieldDef('istasyon', 'İstasyon / tedarikçi', FT.text),
    const FieldDef('notlar', 'Notlar', FT.multiline),
  ],
  titleOf: (r) => '${fmtNum(r.n('litre'))} L · ${r.s('kayit_turu').isEmpty ? fuelStation : r.s('kayit_turu')}',
  subtitleOf: (r) {
    final m = r.s('makine_id').isEmpty ? '' : '${refName(r.s('makine_id'))} · ';
    return '$m${fmtDate(r.date)} · ${fmtTL(r.n('fiyat'))}/L';
  },
  info: (r) => [
    InfoLine('Toplam yakıt gideri', fmtTL(fuelAmount(r))),
    if (!fuelIsExpense(r)) const InfoLine('Not', 'Depodan verilen yakıt ayrıca gider yazılmaz'),
  ],
  trailingValue: (r) => fuelAmount(r),
  sort: _byDateDesc,
);

final EntityDef staffDef = EntityDef(
  type: T.personel,
  title: 'Personel',
  singular: 'Personel',
  icon: Icons.engineering,
  fields: [
    const FieldDef('ad', 'Personel adı', FT.text, required: true),
    const FieldDef('gorev', 'Görevi', FT.text, hint: 'Operatör, şoför...'),
    const FieldDef('telefon', 'Telefon', FT.phone),
    const FieldDef('maas', 'Net maaş', FT.money, group: 'Aylık maliyetler'),
    const FieldDef('sgk', 'SGK / işveren gideri', FT.money),
    const FieldDef('yemek', 'Yemek gideri', FT.money),
    const FieldDef('yol', 'Yol gideri', FT.money),
    const FieldDef('fazla_mesai', 'Fazla mesai', FT.money),
    const FieldDef('prim', 'Prim', FT.money),
    FieldDef('aylik_gun', 'Aylık çalışma günü', FT.number, unit: 'gün', def: () => 26),
    FieldDef('aylik_saat', 'Aylık çalışma saati', FT.number, unit: 'saat', def: () => 225),
    const FieldDef('ise_baslama', 'İşe başlama tarihi', FT.date),
    const FieldDef('pasif', 'Artık çalışmıyor (pasif)', FT.boolean),
    const FieldDef('notlar', 'Notlar', FT.multiline),
  ],
  titleOf: (r) => r.s('ad').isEmpty ? 'Personel #${r.id}' : r.s('ad'),
  subtitleOf: (r) => '${r.s('gorev')}${r.b('pasif') ? ' · Pasif' : ''}',
  info: (r) {
    final per = periodKey(DateTime.now());
    final sm = staffMonth(r, Db.I.list(T.personelOdeme), per);
    return [
      InfoLine('Toplam işveren maliyeti (aylık)', fmtTL(staffEmployerCost(r))),
      InfoLine('Saatlik maliyet', fmtTL(staffHourly(r))),
      InfoLine('Günlük maliyet', fmtTL(staffDaily(r))),
      InfoLine('Bu ay hak ediş (maaş+mesai+prim)', fmtTL(sm.due)),
      InfoLine('Bu ay ödenen maaş', fmtTL(sm.paid)),
      InfoLine('Bu ay avans', fmtTL(sm.advance)),
      InfoLine('Bu ay kalan maaş', fmtTL(sm.remaining), color: sm.remaining > 0 ? lossColor : profitColor),
    ];
  },
  trailingValue: (r) => staffEmployerCost(r),
  sort: (a, b) => a.s('ad').toLowerCase().compareTo(b.s('ad').toLowerCase()),
);

final EntityDef staffPayDef = EntityDef(
  type: T.personelOdeme,
  title: 'Personel ödemeleri',
  singular: 'Personel ödemesi',
  icon: Icons.payments,
  fields: [
    FieldDef('tarih', 'Tarih', FT.date, required: true, def: _today),
    const FieldDef('personel_id', 'Personel', FT.ref, refType: T.personel, required: true),
    FieldDef('odeme_turu', 'Ödeme türü', FT.select,
        options: const ['Maaş', 'Avans', 'Prim', 'Fazla mesai'], def: () => 'Maaş'),
    FieldDef('donem', 'Dönem (yıl-ay)', FT.text, hint: '2026-11', def: () => periodKey(DateTime.now())),
    const FieldDef('tutar', 'Tutar', FT.money, required: true),
    FieldDef('odeme_yontemi', 'Ödeme yöntemi', FT.select, options: paymentMethods, def: () => 'Nakit'),
    const FieldDef('notlar', 'Notlar', FT.multiline),
  ],
  titleOf: (r) => '${refName(r.s('personel_id'))} · ${r.s('odeme_turu')}',
  subtitleOf: (r) => '${fmtDate(r.date)} · Dönem ${r.s('donem')}',
  trailingValue: (r) => r.n('tutar'),
  sort: _byDateDesc,
);

const List<String> maintTypes = [
  'Periyodik bakım',
  'Motor yağı',
  'Filtreler',
  'Hidrolik yağ',
  'Şanzıman yağı',
  'Diferansiyel yağı',
  'Lastik',
  'Akü',
  'Yedek parça',
  'Arıza / tamir',
  'Diğer',
];

final EntityDef maintDef = EntityDef(
  type: T.bakim,
  title: 'Bakım ve arıza kayıtları',
  singular: 'Bakım / arıza kaydı',
  icon: Icons.build,
  fields: [
    FieldDef('tarih', 'Bakım tarihi', FT.date, required: true, def: _today),
    const FieldDef('makine_id', 'Araç / makine', FT.ref, refType: T.makine, required: true),
    FieldDef('tur', 'İşlem türü', FT.select, options: maintTypes, def: () => 'Periyodik bakım'),
    const FieldDef('sayac', 'Bakım anındaki saat / km', FT.number, hint: 'Son bakım saati veya km'),
    const FieldDef('sonraki_sayac', 'Sonraki bakım saati / km', FT.number),
    const FieldDef('sonraki_tarih', 'Sonraki bakım tarihi', FT.date),
    const FieldDef('parca_tutar', 'Parça / malzeme tutarı', FT.money, group: 'Giderler'),
    const FieldDef('iscilik', 'İşçilik gideri', FT.money),
    const FieldDef('servis', 'Servis gideri', FT.money),
    const FieldDef('servis_adi', 'Servis / usta', FT.text),
    FieldDef('odeme_yontemi', 'Ödeme yöntemi', FT.select, options: paymentMethods, def: () => 'Nakit'),
    const FieldDef('aciklama', 'Yapılan işlemler / arıza açıklaması', FT.multiline),
    const FieldDef('fotograflar', 'Bakım faturası fotoğrafı', FT.photos),
  ],
  titleOf: (r) => '${refName(r.s('makine_id'))} · ${r.s('tur')}',
  subtitleOf: (r) {
    final next = r.n('sonraki_sayac') > 0 ? ' · Sonraki: ${fmtNum(r.n('sonraki_sayac'), decimals: 0)}' : '';
    return '${fmtDate(r.date)} · Sayaç ${fmtNum(r.n('sayac'), decimals: 0)}$next';
  },
  info: (r) => [InfoLine('Toplam gider', fmtTL(maintAmount(r)))],
  trailingValue: (r) => maintAmount(r),
  sort: _byDateDesc,
);

final EntityDef cashDef = EntityDef(
  type: T.kasa,
  title: 'Kasa hareketleri',
  singular: 'Kasa hareketi',
  icon: Icons.account_balance_wallet,
  fields: [
    FieldDef('tarih', 'Tarih', FT.date, required: true, def: _today),
    FieldDef('yon', 'Hareket', FT.select, options: const ['gelir', 'gider'], def: () => 'gelir', required: true),
    FieldDef('kategori', 'Kategori', FT.select,
        optionsFn: (d) => d['yon'] == 'gider' ? expenseCategories : incomeCategories),
    const FieldDef('tutar', 'Tutar (KDV dahil, ödenen/alınan)', FT.money, required: true),
    FieldDef('odeme_yontemi', 'Ödeme yöntemi', FT.select, options: paymentMethods, def: () => 'Nakit'),
    FieldDef('is_id', 'İlgili iş (iş tahsilatı ise)', FT.ref,
        refType: T.isKaydi, visibleIf: (d) => d['yon'] == 'gelir'),
    const FieldDef('makine_id', 'İlgili araç (isteğe bağlı)', FT.ref, refType: T.makine),
    const FieldDef('aciklama', 'Açıklama', FT.multiline),
  ],
  titleOf: (r) => r.s('kategori').isEmpty ? (r.s('yon') == 'gelir' ? 'Gelir' : 'Gider') : r.s('kategori'),
  subtitleOf: (r) {
    final job = r.s('is_id').isNotEmpty ? ' · ${refName(r.s('is_id'))}' : '';
    return '${fmtDate(r.date)} · ${r.s('odeme_yontemi')}$job';
  },
  trailingValue: (r) => r.s('yon') == 'gider' ? -r.n('tutar') : r.n('tutar'),
  sort: _byDateDesc,
);

final EntityDef debtDef = EntityDef(
  type: T.alacakBorc,
  title: 'Alacak ve borçlar',
  singular: 'Alacak / borç',
  icon: Icons.swap_horiz,
  fields: [
    FieldDef('tur', 'Tür', FT.select, options: const ['Alacak', 'Borç'], def: () => 'Borç', required: true),
    const FieldDef('kisi', 'Kişi / firma', FT.text, required: true),
    const FieldDef('tutar', 'Toplam tutar', FT.money, required: true),
    const FieldDef('odenen', 'Ödenen / tahsil edilen', FT.money),
    const FieldDef('vade', 'Vade tarihi', FT.date),
    const FieldDef('odendi', 'Tamamen kapandı', FT.boolean),
    const FieldDef('aciklama', 'Açıklama', FT.multiline),
  ],
  titleOf: (r) => '${r.s('tur')} · ${r.s('kisi')}',
  subtitleOf: (r) => 'Vade: ${fmtDate(r.d('vade'))}${r.b('odendi') ? ' · Kapandı' : ''}',
  info: (r) => [InfoLine('Kalan', fmtTL(abRemaining(r)))],
  trailingValue: (r) => r.s('tur') == 'Borç' ? -abRemaining(r) : abRemaining(r),
  sort: (a, b) => (a.d('vade') ?? DateTime(3000)).compareTo(b.d('vade') ?? DateTime(3000)),
);

final List<EntityDef> allEntities = [customerDef, jobDef, fuelDef, staffDef, staffPayDef, maintDef, cashDef, debtDef];

EntityDef? entityFor(String type) {
  if (type == T.makine) return machineEntity;
  for (final e in allEntities) {
    if (e.type == type) return e;
  }
  return null;
}

/// Makine kayıtları özel ekranla düzenlenir; burada yalnızca adlandırma/dışa aktarma için.
final EntityDef machineEntity = EntityDef(
  type: T.makine,
  title: 'Makineler',
  singular: 'Makine',
  icon: Icons.agriculture,
  fields: const [
    FieldDef('ad', 'Ad', FT.text),
    FieldDef('tur', 'Tür', FT.text),
    FieldDef('marka_model', 'Marka model', FT.text),
    FieldDef('model_yili', 'Model yılı', FT.number),
    FieldDef('plaka', 'Plaka', FT.text),
    FieldDef('piyasa_degeri', 'Piyasa değeri', FT.money),
    FieldDef('guncel_saat', 'Güncel saat', FT.number),
    FieldDef('guncel_km', 'Güncel km', FT.number),
  ],
  titleOf: machineName,
  subtitleOf: (r) => machineTypes[r.s('tur')] ?? '',
);
