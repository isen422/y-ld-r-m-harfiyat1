import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// Yerel SQLite veri tabanı. Tüm kayıtlar başlangıçta belleğe alınır,
/// her değişiklik anında veri tabanına yazılır (uygulama kapansa da kaybolmaz).
class Db {
  static final Db I = Db._();
  Db._();

  Database? _db;
  final Map<String, List<Rec>> _cache = {};
  final Map<String, String> _settings = {};

  /// Herhangi bir veri değiştiğinde artar; ekranlar bunu dinler.
  final ValueNotifier<int> changes = ValueNotifier<int>(0);

  Database get db => _db!;

  Future<void> init() async {
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dir, 'yildirim_hafriyat.db'),
      version: 1,
      onCreate: (db, v) async {
        await db.execute('''
          CREATE TABLE kayitlar (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            tur TEXT NOT NULL,
            veri TEXT NOT NULL,
            olusturma TEXT,
            guncelleme TEXT
          )''');
        await db.execute('CREATE INDEX idx_kayit_tur ON kayitlar(tur)');
        await db.execute('CREATE TABLE ayarlar (anahtar TEXT PRIMARY KEY, deger TEXT)');
      },
    );
    await _loadAll();
  }

  Future<void> _loadAll() async {
    _cache.clear();
    final rows = await db.query('kayitlar', orderBy: 'id');
    for (final r in rows) {
      try {
        final rec = Rec.fromRow(r);
        _cache.putIfAbsent(rec.type, () => []).add(rec);
      } catch (_) {
        // bozuk satır atlanır
      }
    }
    _settings.clear();
    final srows = await db.query('ayarlar');
    for (final s in srows) {
      _settings[s['anahtar'] as String] = (s['deger'] ?? '').toString();
    }
  }

  void _notify() => changes.value++;

  /// Belirli türdeki kayıtlar (en yeni önce değil, ekleme sırasına göre).
  List<Rec> list(String type) => List<Rec>.unmodifiable(_cache[type] ?? const <Rec>[]);

  List<Rec> get allRecords => _cache.values.expand((e) => e).toList();

  Rec? byId(int? id) {
    if (id == null) return null;
    for (final l in _cache.values) {
      for (final r in l) {
        if (r.id == id) return r;
      }
    }
    return null;
  }

  Rec? byIdStr(String? id) => byId(int.tryParse(id ?? ''));

  Future<Rec> save(Rec r) async {
    r.updated = DateTime.now();
    if (r.id == null) {
      r.created = DateTime.now();
      final row = r.toRow()..remove('id');
      r.id = await db.insert('kayitlar', row);
      _cache.putIfAbsent(r.type, () => []).add(r);
    } else {
      await db.update('kayitlar', r.toRow(), where: 'id = ?', whereArgs: [r.id]);
      final l = _cache.putIfAbsent(r.type, () => []);
      final idx = l.indexWhere((e) => e.id == r.id);
      if (idx >= 0) {
        l[idx] = r;
      } else {
        l.add(r);
      }
    }
    _notify();
    return r;
  }

  Future<void> delete(Rec r) async {
    if (r.id == null) return;
    await db.delete('kayitlar', where: 'id = ?', whereArgs: [r.id]);
    _cache[r.type]?.removeWhere((e) => e.id == r.id);
    _notify();
  }

  Future<Rec> duplicate(Rec r) async {
    final c = r.copy();
    final title = c.data['ad'] ?? c.data['baslik'];
    if (title is String && title.isNotEmpty) {
      c.data[c.data.containsKey('ad') ? 'ad' : 'baslik'] = '$title (kopya)';
    }
    return save(c);
  }

  // ---- Ayarlar ----
  String setting(String key, [String def = '']) => _settings[key] ?? def;
  Map<String, String> get settings => Map<String, String>.from(_settings);

  Future<void> setSetting(String key, String value) async {
    _settings[key] = value;
    await db.insert('ayarlar', {'anahtar': key, 'deger': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
    _notify();
  }

  /// Geri yükleme: mevcut tüm veriyi siler ve yedektekini yazar.
  Future<void> replaceAll(List<Rec> recs, Map<String, String> settings, {bool keepSecurity = true}) async {
    final keep = <String, String>{};
    if (keepSecurity) {
      for (final k in ['pin_hash', 'biyometrik']) {
        if (_settings.containsKey(k)) keep[k] = _settings[k]!;
      }
    }
    await db.transaction((txn) async {
      await txn.delete('kayitlar');
      await txn.delete('ayarlar');
      for (final r in recs) {
        final row = r.toRow();
        await txn.insert('kayitlar', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      final all = Map<String, String>.from(settings)..addAll(keep);
      for (final e in all.entries) {
        await txn.insert('ayarlar', {'anahtar': e.key, 'deger': e.value},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    await _loadAll();
    _notify();
  }

  Future<void> wipe() async {
    await db.delete('kayitlar');
    await _loadAll();
    _notify();
  }
}
