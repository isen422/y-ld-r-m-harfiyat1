import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../core/calc/pricing.dart';
import '../../core/db.dart';
import '../../core/format.dart';
import '../../core/machine_defs.dart';
import '../../core/models.dart';
import '../../core/settings.dart';
import '../../services/auth.dart';
import '../../services/files.dart';
import '../../services/notify.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import 'fuel.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // metin ayarları için denetleyiciler
  final Map<String, TextEditingController> _c = {};

  TextEditingController _ctl(String key, {bool number = false, double? def}) {
    return _c.putIfAbsent(key, () {
      final v = S.str(key);
      if (number && v.isEmpty && def != null) return TextEditingController(text: rawNum(def));
      return TextEditingController(text: number ? rawNum(parseNum(v) ?? (v.isEmpty ? null : v)) : v);
    });
  }

  Widget _text(String key, String label, {String? suffix, bool number = false, int lines = 1, double? def}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: _ctl(key, number: number, def: def),
        maxLines: lines,
        keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        decoration: InputDecoration(labelText: label, suffixText: suffix),
        onChanged: (s) {
          if (number) {
            final v = parseNum(s);
            S.put(key, v == null ? '' : v.toString());
          } else {
            S.put(key, s);
          }
        },
      ),
    );
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pinDialog() async {
    final c1 = TextEditingController();
    final c2 = TextEditingController();
    String? err;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('PIN belirle'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: c1, obscureText: true, keyboardType: TextInputType.number, maxLength: 8, decoration: const InputDecoration(labelText: 'Yeni PIN (4-8 rakam)')),
            TextField(controller: c2, obscureText: true, keyboardType: TextInputType.number, maxLength: 8, decoration: const InputDecoration(labelText: 'PIN tekrar')),
            if (err != null) Text(err!, style: const TextStyle(color: Colors.red)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(
                onPressed: () {
                  if (!RegExp(r'^\d{4,8}$').hasMatch(c1.text)) {
                    setD(() => err = 'PIN 4-8 rakam olmalı.');
                  } else if (c1.text != c2.text) {
                    setD(() => err = 'PIN\'ler aynı değil.');
                  } else {
                    Navigator.pop(ctx, true);
                  }
                },
                child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await Auth.setPin(c1.text);
      if (mounted) setState(() {});
    }
  }

  Future<void> _restoreDialog() async {
    final backups = await Files.listBackups();
    if (!mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Geri yükle'),
        children: [
          SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, '__file__'),
              child: const Row(children: [Icon(Icons.folder_open), SizedBox(width: 8), Expanded(child: Text('Dosyadan seç (.json)'))])),
          const Divider(),
          if (backups.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Uygulama içi yedek yok.')),
          for (final f in backups.take(15)) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, f.path), child: Text(p.basename(f.path), style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    if (!await confirm(context, 'Mevcut TÜM veriler silinip seçilen yedek yüklenecek (öncesinde otomatik güvenlik yedeği alınır). Devam edilsin mi?', yes: 'Geri yükle')) return;
    try {
      if (choice == '__file__') {
        final done = await Files.pickAndRestore();
        if (!done) return;
      } else {
        await Files.restoreFromFile(File(choice));
      }
      if (mounted) {
        snack(context, 'Yedek geri yüklendi (${Db.I.allRecords.length} kayıt).');
        setState(() => _c.clear());
      }
    } on FormatException catch (e) {
      if (mounted) snack(context, e.message);
    } catch (e) {
      if (mounted) snack(context, 'Geri yükleme başarısız: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(children: [
        Section('Firma bilgileri (teklif ve raporlarda görünür)', [
          _text('firma_adi', 'Firma adı'),
          _text('firma_adres', 'Adres', lines: 2),
          _text('firma_tel', 'Telefon'),
          _text('firma_eposta', 'E-posta'),
          _text('firma_vergi', 'Vergi dairesi / numarası'),
          _text('varsayilan_odeme', 'Varsayılan ödeme şartları', lines: 2),
          Row(children: [
            if (S.str('logo_yolu').isNotEmpty && File(S.str('logo_yolu')).existsSync())
              Padding(padding: const EdgeInsets.only(right: 12), child: Image.file(File(S.str('logo_yolu')), width: 48, height: 48))
            else
              Padding(padding: const EdgeInsets.only(right: 12), child: Image.asset('assets/images/logo.png', width: 48, height: 48)),
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () async {
                      final path = await Files.pickLogo();
                      if (path != null) {
                        await S.put('logo_yolu', path);
                        setState(() {});
                      }
                    },
                    icon: const Icon(Icons.image),
                    label: const Text('Firma logosu seç'))),
          ]),
        ], icon: Icons.business),
        Section('Fiyat ve vergi varsayılanları', [
          Row(children: [
            Expanded(child: Text('Mazot litre fiyatı: ${S.fuelPrice > 0 ? fmtTL(S.fuelPrice) : 'girilmemiş'}', style: const TextStyle(fontWeight: FontWeight.bold))),
            TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FuelScreen())), child: const Text('Değiştir')),
          ]),
          const Gap(6),
          _text('kdv_orani', 'Varsayılan KDV oranı', suffix: '%', number: true, def: 20),
          _text('kar_orani', 'Varsayılan kâr oranı', suffix: '%', number: true, def: 20),
          DropdownButtonFormField<String>(
            value: S.str('kar_modu', 'markup'),
            decoration: const InputDecoration(labelText: 'Kâr yöntemi'),
            items: const [
              DropdownMenuItem(value: 'markup', child: Text('Maliyet üzerine kâr')),
              DropdownMenuItem(value: 'margin', child: Text('Satış üzerinden kâr marjı')),
            ],
            onChanged: (v) async {
              await S.put('kar_modu', v ?? 'markup');
              setState(() {});
            },
          ),
          const Gap(10),
          _text('vergi_orani', 'Gelir/kurumlar vergisi oranı (boşsa vergi sonrası kâr hesaplanmaz)', suffix: '%', number: true),
        ], icon: Icons.percent),
        Section('Görünüm', [
          DropdownButtonFormField<String>(
            value: S.str('tema', 'sistem'),
            decoration: const InputDecoration(labelText: 'Tema'),
            items: const [
              DropdownMenuItem(value: 'sistem', child: Text('Sistem')),
              DropdownMenuItem(value: 'acik', child: Text('Açık')),
              DropdownMenuItem(value: 'koyu', child: Text('Koyu')),
            ],
            onChanged: (v) async {
              await S.put('tema', v ?? 'sistem');
              setState(() {});
            },
          ),
        ], icon: Icons.palette),
        Section('Bakım bildirimleri', [
          _text('bakim_esik_saat', 'Makinelerde uyarı eşiği', suffix: 'saat kala', number: true, def: 25),
          _text('bakim_esik_km', 'Kamyonlarda uyarı eşiği', suffix: 'km kala', number: true, def: 1000),
          _text('bakim_esik_gun', 'Tarih bazlı uyarı eşiği', suffix: 'gün kala', number: true, def: 7),
          OutlinedButton.icon(
              onPressed: () async {
                await Notify.requestPermission();
                await Notify.checkMaintenance();
                if (mounted) snack(context, 'Bildirim izni istendi, bakımlar kontrol edildi.');
              },
              icon: const Icon(Icons.notifications_active),
              label: const Text('Bildirim iznini ver / şimdi kontrol et')),
        ], icon: Icons.notifications),
        Section('Güvenlik', [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.pin),
            title: Text(Auth.hasPin ? 'PIN kilidi açık' : 'PIN kilidi kapalı'),
            trailing: Auth.hasPin
                ? TextButton(
                    onPressed: () async {
                      if (await confirm(context, 'PIN kilidi kaldırılsın mı?', yes: 'Kaldır')) {
                        await Auth.setPin(null);
                        setState(() {});
                      }
                    },
                    child: const Text('Kaldır'))
                : null,
            onTap: _pinDialog,
          ),
          if (Auth.hasPin)
            FutureBuilder<bool>(
              future: Auth.canBiometric(),
              builder: (_, s) => SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Parmak izi / yüz tanıma ile aç'),
                subtitle: s.data == false ? const Text('Bu cihazda biyometrik kilit kullanılamıyor.') : null,
                value: Auth.biometricEnabled,
                onChanged: s.data == true
                    ? (v) async {
                        if (v && !await Auth.biometric()) return;
                        await S.put('biyometrik', v.toString());
                        setState(() {});
                      }
                    : null,
              ),
            ),
        ], icon: Icons.lock),
        Section('Yedekleme', [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Günlük otomatik yerel yedek'),
            subtitle: Text(S.str('son_oto_yedek').isEmpty ? 'Henüz alınmadı' : 'Son: ${fmtDateTime(DateTime.tryParse(S.str('son_oto_yedek')))}'),
            value: S.flag('oto_yedek', true),
            onChanged: (v) async {
              await S.put('oto_yedek', v.toString());
              setState(() {});
            },
          ),
          Row(children: [
            Expanded(
                child: FilledButton.icon(
                    onPressed: () async {
                      final f = await Files.writeBackup();
                      if (mounted) snack(context, 'Yedek alındı: ${p.basename(f.path)}');
                    },
                    icon: const Icon(Icons.backup),
                    label: const Text('YEDEK AL'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(onPressed: _restoreDialog, icon: const Icon(Icons.restore), label: const Text('Geri yükle'))),
          ]),
          const Gap(8),
          OutlinedButton.icon(
              onPressed: () async {
                final f = await Files.writeBackup();
                await Files.share([f], text: 'Yıldırım Hafriyat PRO yedeği');
              },
              icon: const Icon(Icons.share),
              label: const Text('Yedeği paylaş / Drive\'a gönder (JSON)')),
          const Text('Yedekler uygulama klasöründe tutulur. Telefonu değiştirirseniz yedeği paylaşarak saklayın.', style: TextStyle(fontSize: 11)),
        ], icon: Icons.backup),
        Section('Veri', [
          OutlinedButton.icon(
              onPressed: () async {
                if (await confirm(context, 'Eksik örnek profiller (JCB 3CX, 10 teker kamyon) yeniden eklensin mi?', yes: 'Ekle')) {
                  await seedSamples(force: true);
                  if (mounted) snack(context, 'Örnek profiller eklendi.');
                }
              },
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('Örnek araç profillerini ekle')),
          const Gap(8),
          OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
              onPressed: () async {
                if (await confirm(context, 'TÜM kayıtlar kalıcı olarak silinecek (ayarlar kalır). Bu işlem geri alınamaz. Önce yedek almanız önerilir.', yes: 'Tümünü sil')) {
                  await Files.writeBackup(auto: true);
                  await Db.I.wipe();
                  if (mounted) snack(context, 'Tüm kayıtlar silindi (güvenlik yedeği alındı).');
                }
              },
              icon: const Icon(Icons.delete_forever),
              label: const Text('Tüm kayıtları sil')),
        ], icon: Icons.storage),
        const Padding(padding: EdgeInsets.all(16), child: Text('YILDIRIM HAFRİYAT PRO · Sürüm 1.0.0\nİnternet gerektirmez, reklam ve abonelik yoktur.', style: TextStyle(fontSize: 12))),
      ]),
    );
  }
}

/// Örnek profilleri ekler. [force] false ise yalnızca hiç makine yoksa ve daha önce eklenmemişse.
Future<void> seedSamples({bool force = false}) async {
  if (!force) {
    if (S.flag('ornek_eklendi') || Db.I.list(T.makine).isNotEmpty) return;
  }
  Future<void> add(Map<String, dynamic> d) async {
    final exists = Db.I.list(T.makine).any((m) => m.s('ad') == d['ad']);
    if (!exists) await Db.I.save(Rec(type: T.makine, data: d));
  }

  await add(sampleJcb());
  await add(sampleTruck());
  await S.put('ornek_eklendi', 'true');
}

// ProfitMode import kullanımı için
ProfitMode get defaultProfitMode => S.profitMode;
