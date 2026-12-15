import 'calc/depreciation.dart';
import 'entities.dart';
import 'models.dart';

List<String> get _depKeys => ['saat', 'km', 'yil', 'sabit', 'yok'];

const _baz = ['piyasa', 'satin'];

bool _useOwnFuel(Map<String, dynamic> d) => d['guncel_mazot'] == false || d['guncel_mazot'] == 'false';

List<FieldDef> _depFields({required bool truck}) => [
      FieldDef('amortisman_yontem', 'Amortisman yöntemi', FT.select,
          options: _depKeys, def: () => truck ? 'km' : 'saat', group: 'Amortisman ve değer kaybı'),
      FieldDef('amortisman_baz', 'Amortisman esası', FT.select, options: _baz, def: () => 'piyasa'),
      const FieldDef('sabit_oran', 'Yıllık sabit değer kaybı oranı', FT.percent,
          hint: 'Yalnızca sabit oranlı yöntemde'),
    ];

/// Kepçe ve diğer iş makineleri için alanlar
final List<FieldDef> machineFields = [
  FieldDef('ad', 'Profil adı', FT.text, required: true, group: 'Makine bilgileri'),
  FieldDef('tur', 'Makine türü', FT.select,
      options: machineTypes.keys.where((k) => !isTruckType(k)).toList(), def: () => 'kazici_yukleyici'),
  const FieldDef('marka_model', 'Marka ve model', FT.text),
  const FieldDef('model_yili', 'Model yılı', FT.number),
  const FieldDef('plaka', 'Plaka / seri no', FT.text),
  const FieldDef('piyasa_degeri', 'Makinenin güncel piyasa değeri', FT.money, group: 'Değer ve ömür'),
  const FieldDef('satin_alma', 'Satın alma bedeli', FT.money),
  const FieldDef('satis_degeri', 'Tahmini satış değeri (ömür sonu)', FT.money),
  const FieldDef('guncel_saat', 'Güncel çalışma saati', FT.number, unit: 'saat'),
  const FieldDef('ekonomik_omur_saat', 'Tahmini ekonomik ömrü (toplam saat)', FT.number, unit: 'saat'),
  const FieldDef('ekonomik_omur_yil', 'Tahmini ekonomik ömrü (yıl, yıllık amortisman için)', FT.number, unit: 'yıl'),
  const FieldDef('aylik_saat', 'Aylık çalışma saati', FT.number, unit: 'saat', group: 'Çalışma süresi'),
  const FieldDef('yillik_saat', 'Yıllık çalışma saati (boşsa aylık × 12)', FT.number, unit: 'saat'),
  FieldDef('aylik_gun', 'Aylık çalışma günü', FT.number, unit: 'gün', def: () => 25),
  const FieldDef('yakit_lph', 'Saatlik mazot tüketimi', FT.number, unit: 'L/saat', group: 'Yakıt'),
  FieldDef('guncel_mazot', 'Genel (güncel) mazot fiyatını kullan', FT.boolean, def: () => true),
  FieldDef('mazot_fiyat', 'Bu makine için mazot litre fiyatı', FT.money, visibleIf: _useOwnFuel),
  const FieldDef('operator_maas', 'Operatör maaşı', FT.money, group: 'Personel (aylık)'),
  const FieldDef('sgk', 'İşveren SGK maliyeti', FT.money),
  const FieldDef('yemek', 'Yemek gideri', FT.money),
  const FieldDef('yol', 'Yol gideri', FT.money),
  const FieldDef('fazla_mesai', 'Fazla mesai', FT.money),
  const FieldDef('yedek_parca_aylik', 'Yedek parça giderleri (aylık ortalama)', FT.money, group: 'Diğer giderler'),
  const FieldDef('tamir_aylik', 'Tamir ve bakım giderleri (aylık ortalama)', FT.money),
  const FieldDef('sigorta_yillik', 'Sigorta giderleri (yıllık)', FT.money),
  const FieldDef('faiz_aylik', 'Finansman / kredi FAİZ gideri (aylık, anapara hariç)', FT.money),
  const FieldDef('genel_aylik', 'Genel işletme giderleri (aylık)', FT.money),
  const FieldDef('ariza_pct', 'Beklenmedik arıza payı (bakım-onarımın %)', FT.percent),
  ..._depFields(truck: false),
];

/// Kamyon / tır alanları
final List<FieldDef> truckFields = [
  FieldDef('ad', 'Profil adı', FT.text, required: true, group: 'Araç bilgileri'),
  FieldDef('tur', 'Araç türü', FT.select, options: const ['kamyon', 'tir'], def: () => 'kamyon'),
  const FieldDef('marka_model', 'Kamyon marka ve modeli', FT.text),
  const FieldDef('model_yili', 'Model yılı', FT.number),
  const FieldDef('plaka', 'Plaka', FT.text),
  const FieldDef('piyasa_degeri', 'Güncel piyasa değeri', FT.money, group: 'Değer ve ömür'),
  const FieldDef('satin_alma', 'Satın alma bedeli', FT.money),
  const FieldDef('satis_degeri', 'Tahmini satış değeri (ömür sonu)', FT.money),
  const FieldDef('guncel_km', 'Güncel kilometre', FT.number, unit: 'km'),
  const FieldDef('ekonomik_omur_km', 'Tahmini ekonomik ömrü (toplam km)', FT.number, unit: 'km'),
  const FieldDef('guncel_saat', 'Güncel çalışma saati (saat bazlı amortisman için)', FT.number, unit: 'saat'),
  const FieldDef('ekonomik_omur_saat', 'Ekonomik ömür (saat)', FT.number, unit: 'saat'),
  const FieldDef('ekonomik_omur_yil', 'Ekonomik ömür (yıl)', FT.number, unit: 'yıl'),
  const FieldDef('kapasite_ton', 'Taşıma kapasitesi', FT.number, unit: 'ton', group: 'Yük'),
  const FieldDef('kapasite_m3', 'Kasa hacmi (isteğe bağlı)', FT.number, unit: 'm³'),
  const FieldDef('yogunluk', 'Malzeme yoğunluğu', FT.number, unit: 'ton/m³'),
  const FieldDef('yakit_dolu', 'Dolu yakıt tüketimi', FT.number, unit: 'L/100 km', group: 'Yakıt'),
  const FieldDef('yakit_bos', 'Boş yakıt tüketimi', FT.number, unit: 'L/100 km'),
  const FieldDef('rolanti_lph', 'Rölanti yakıt tüketimi', FT.number, unit: 'L/saat'),
  FieldDef('guncel_mazot', 'Genel (güncel) mazot fiyatını kullan', FT.boolean, def: () => true),
  FieldDef('mazot_fiyat', 'Bu araç için mazot litre fiyatı', FT.money, visibleIf: _useOwnFuel),
  const FieldDef('operator_maas', 'Şoför maaşı', FT.money, group: 'Personel (aylık)'),
  const FieldDef('sgk', 'SGK maliyeti', FT.money),
  const FieldDef('yemek', 'Yemek gideri', FT.money),
  const FieldDef('yol', 'Yol gideri', FT.money),
  const FieldDef('fazla_mesai', 'Fazla mesai', FT.money),
  FieldDef('aylik_gun', 'Aylık çalışma günü', FT.number, unit: 'gün', def: () => 25, group: 'Çalışma'),
  const FieldDef('aylik_saat', 'Aylık çalışma saati', FT.number, unit: 'saat'),
  const FieldDef('aylik_km', 'Aylık kilometre', FT.number, unit: 'km'),
  const FieldDef('aylik_sefer', 'Aylık sefer sayısı', FT.number),
  const FieldDef('lastik_adet', 'Lastik adedi', FT.number, group: 'Lastik'),
  const FieldDef('lastik_fiyat', 'Lastik fiyatı (adet)', FT.money),
  const FieldDef('lastik_omur_km', 'Lastik kullanım ömrü', FT.number, unit: 'km'),
  const FieldDef('adblue_aylik', 'AdBlue gideri (aylık)', FT.money, group: 'Sabit ve diğer giderler'),
  const FieldDef('muayene_yillik', 'Muayene gideri (yıllık)', FT.money),
  const FieldDef('trafik_yillik', 'Trafik sigortası (yıllık)', FT.money),
  const FieldDef('kasko_yillik', 'Kasko (yıllık)', FT.money),
  const FieldDef('mtv_yillik', 'Motorlu taşıtlar vergisi (yıllık)', FT.money),
  const FieldDef('tamir_aylik', 'Tamir giderleri (aylık ortalama)', FT.money),
  const FieldDef('otoyol_aylik', 'Otoyol ve geçiş ücretleri (aylık)', FT.money),
  const FieldDef('faiz_aylik', 'Finansman FAİZ gideri (aylık, anapara hariç)', FT.money),
  const FieldDef('diger_aylik', 'Diğer giderler (aylık)', FT.money),
  const FieldDef('git_km', 'Gidiş mesafesi (dolu)', FT.number, unit: 'km', group: 'Örnek sefer (isteğe bağlı)'),
  const FieldDef('don_km', 'Dönüş mesafesi', FT.number, unit: 'km'),
  const FieldDef('donus_dolu', 'Dönüş dolu', FT.boolean),
  const FieldDef('yukleme_dk', 'Yükleme süresi', FT.number, unit: 'dk'),
  const FieldDef('bosaltma_dk', 'Boşaltma süresi', FT.number, unit: 'dk'),
  const FieldDef('bekleme_dk', 'Bekleme süresi', FT.number, unit: 'dk'),
  const FieldDef('gidis_dk', 'Gidiş yol süresi', FT.number, unit: 'dk'),
  const FieldDef('donus_dk', 'Dönüş yol süresi', FT.number, unit: 'dk'),
  ..._depFields(truck: true),
];

/// Başlangıç profilleri (düzenlenebilir örnekler). Girilmeyen kalemler boş bırakılır; hesapta eksik bilgi uyarısı çıkar.
Map<String, dynamic> sampleJcb() => {
      'ad': 'JCB 3CX',
      'tur': 'kazici_yukleyici',
      'marka_model': 'JCB 3CX',
      'model_yili': 2011,
      'piyasa_degeri': 2500000,
      'aylik_saat': 100,
      'aylik_gun': 25,
      'yakit_lph': 8.5,
      'guncel_mazot': true,
      'operator_maas': 90000,
      'sgk': 15000,
      'amortisman_yontem': 'saat',
      'amortisman_baz': 'piyasa',
      'bakim_kalemleri': [
        {'ad': 'Motor yağı', 'tutar': '', 'adet': 1, 'periyot': 250, 'birim': 'saat'},
        {'ad': 'Yağ filtresi', 'tutar': '', 'adet': 1, 'periyot': 250, 'birim': 'saat'},
        {'ad': 'Mazot filtresi', 'tutar': '', 'adet': 1, 'periyot': 500, 'birim': 'saat'},
        {'ad': 'Hava filtresi', 'tutar': '', 'adet': 1, 'periyot': 500, 'birim': 'saat'},
        {'ad': 'Hidrolik yağ', 'tutar': '', 'adet': 1, 'periyot': 2000, 'birim': 'saat'},
        {'ad': 'Şanzıman yağı', 'tutar': '', 'adet': 1, 'periyot': 1000, 'birim': 'saat'},
        {'ad': 'Gres', 'tutar': '', 'adet': 1, 'periyot': 100, 'birim': 'saat'},
        {'ad': 'Lastik', 'tutar': '', 'adet': 4, 'periyot': '', 'birim': 'saat'},
        {'ad': 'Akü', 'tutar': '', 'adet': 1, 'periyot': 36, 'birim': 'ay'},
      ],
    };

Map<String, dynamic> sampleTruck() => {
      'ad': '10 teker hafriyat kamyonu',
      'tur': 'kamyon',
      'piyasa_degeri': 1300000,
      'kapasite_ton': 25,
      'yakit_dolu': 35,
      'guncel_mazot': true,
      'operator_maas': 60000,
      'sgk': 15000,
      'aylik_sefer': 100,
      'aylik_gun': 25,
      'amortisman_yontem': 'km',
      'amortisman_baz': 'piyasa',
      'bakim_kalemleri': [
        {'ad': 'Motor yağı + filtre', 'tutar': '', 'adet': 1, 'periyot': 15000, 'birim': 'km'},
        {'ad': 'Mazot filtresi', 'tutar': '', 'adet': 1, 'periyot': 30000, 'birim': 'km'},
        {'ad': 'Hava filtresi', 'tutar': '', 'adet': 1, 'periyot': 30000, 'birim': 'km'},
        {'ad': 'Şanzıman yağı', 'tutar': '', 'adet': 1, 'periyot': 100000, 'birim': 'km'},
        {'ad': 'Diferansiyel yağı', 'tutar': '', 'adet': 1, 'periyot': 100000, 'birim': 'km'},
        {'ad': 'Akü', 'tutar': '', 'adet': 2, 'periyot': 36, 'birim': 'ay'},
      ],
    };

/// depMethodLabels yalnızca içe aktarmanın kullanılması için
final Map<String, String> depLabelsRef = depMethodLabels;
