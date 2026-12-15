import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/db.dart';
import '../core/entities.dart';
import '../core/format.dart';
import '../core/models.dart';
import 'backup_codec.dart';

class Files {
  static Future<Directory> _dir(String name) async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory(p.join(base.path, name));
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static String _stamp() {
    final n = DateTime.now();
    return '${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}${two(n.second)}';
  }

  // ---------------- Yedekleme ----------------

  static Future<File> writeBackup({bool auto = false}) async {
    final d = await _dir('yedekler');
    final f = File(p.join(d.path, '${auto ? 'oto' : 'yedek'}_yildirim_${_stamp()}.json'));
    await f.writeAsString(encodeBackup(Db.I.allRecords, Db.I.settings..remove('pin_hash')));
    return f;
  }

  static Future<List<File>> listBackups() async {
    final d = await _dir('yedekler');
    final files = d.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  /// Günde bir kez otomatik yerel yedek alır; en son 10 otomatik yedek saklanır.
  static Future<void> autoBackupIfNeeded() async {
    try {
      final last = DateTime.tryParse(Db.I.setting('son_oto_yedek'));
      if (last != null && DateTime.now().difference(last).inHours < 24) return;
      if (Db.I.allRecords.isEmpty) return;
      await writeBackup(auto: true);
      await Db.I.setSetting('son_oto_yedek', DateTime.now().toIso8601String());
      final autos = (await listBackups()).where((f) => p.basename(f.path).startsWith('oto_')).toList();
      for (var i = 10; i < autos.length; i++) {
        await autos[i].delete();
      }
    } catch (_) {}
  }

  static Future<void> restoreFromFile(File f) async {
    final text = await f.readAsString();
    final b = decodeBackup(text);
    // Geri yüklemeden önce mevcut durumun güvenlik yedeği
    await writeBackup(auto: true);
    await Db.I.replaceAll(b.records, b.settings);
  }

  /// Kullanıcının seçtiği JSON dosyasından geri yükler. İptal edilirse false.
  static Future<bool> pickAndRestore() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.any);
    if (res == null || res.files.isEmpty || res.files.first.path == null) return false;
    await restoreFromFile(File(res.files.first.path!));
    return true;
  }

  static Future<void> share(List<File> files, {String? text}) async {
    await SharePlus.instance.share(ShareParams(
      files: files.map((f) => XFile(f.path)).toList(),
      text: text,
    ));
  }

  static Future<File> writeTemp(String name, List<int> bytes) async {
    final d = await _dir('disari_aktarim');
    final f = File(p.join(d.path, name));
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  // ---------------- Fotoğraf ----------------

  static Future<String?> pickPhoto({bool camera = false}) async {
    final x = await ImagePicker().pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery, imageQuality: 70, maxWidth: 1800);
    if (x == null) return null;
    final d = await _dir('fotograflar');
    final target = p.join(d.path, 'foto_${_stamp()}${p.extension(x.path).isEmpty ? '.jpg' : p.extension(x.path)}');
    await File(x.path).copy(target);
    return target;
  }

  static Future<String?> pickLogo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800);
    if (x == null) return null;
    final d = await _dir('logo');
    final target = p.join(d.path, 'logo_${_stamp()}${p.extension(x.path).isEmpty ? '.png' : p.extension(x.path)}');
    await File(x.path).copy(target);
    return target;
  }

  // ---------------- Dışa aktarma ----------------

  /// Bir türün kayıtlarını tablo olarak hazırlar: [başlıklar, satırlar...]
  static List<List<String>> table(String type) {
    final e = entityFor(type);
    final recs = Db.I.list(type);
    if (e == null) return [];
    final header = <String>['No', ...e.fields.where((f) => f.type != FT.photos).map((f) => f.label)];
    final infoLabels = <String>[];
    if (e.info != null && recs.isNotEmpty) {
      infoLabels.addAll(e.info!(recs.first).map((l) => l.label));
    }
    header.addAll(infoLabels);
    final rows = <List<String>>[header];
    for (final r in recs) {
      final row = <String>[r.id.toString()];
      for (final f in e.fields.where((f) => f.type != FT.photos)) {
        row.add(cellText(f, r[f.key]));
      }
      if (e.info != null) {
        final info = e.info!(r);
        for (final lbl in infoLabels) {
          final match = info.where((l) => l.label == lbl);
          row.add(match.isEmpty ? '' : match.first.value);
        }
      }
      rows.add(row);
    }
    return rows;
  }

  static String cellText(FieldDef f, dynamic v) {
    if (v == null) return '';
    switch (f.type) {
      case FT.money:
      case FT.number:
      case FT.percent:
        return hasValue(v) ? fmtNum(toD(v)) : '';
      case FT.date:
        return fmtDate(parseDate(v));
      case FT.ref:
        return hasValue(v) ? refName(v.toString()) : '';
      case FT.multiRef:
        return v is List ? v.map((e) => refName(e.toString())).join(', ') : '';
      case FT.boolean:
        return v == true || v == 'true' ? 'Evet' : 'Hayır';
      default:
        return v.toString();
    }
  }

  /// CSV (Excel Türkçe uyumlu: UTF-8 BOM ve ; ayırıcı)
  static List<int> toCsv(List<List<String>> rows) {
    String esc(String s) {
      if (s.contains(';') || s.contains('"') || s.contains('\n')) {
        return '"${s.replaceAll('"', '""')}"';
      }
      return s;
    }

    final text = rows.map((r) => r.map(esc).join(';')).join('\r\n');
    return [0xEF, 0xBB, 0xBF, ...utf8.encode(text)];
  }

  /// Basit .xlsx üretici (her sayfa bir tablo). Hücreler metin olarak yazılır.
  static Uint8List toXlsx(Map<String, List<List<String>>> sheets) {
    String x(String s) => s
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;');
    String col(int i) {
      var n = i + 1;
      var s = '';
      while (n > 0) {
        final m = (n - 1) % 26;
        s = String.fromCharCode(65 + m) + s;
        n = (n - 1) ~/ 26;
      }
      return s;
    }

    final names = sheets.keys.toList();
    final archive = Archive();
    void add(String name, String content) {
      final bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    }

    add('[Content_Types].xml',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>${[
      for (var i = 0; i < names.length; i++)
        '<Override PartName="/xl/worksheets/sheet${i + 1}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
    ].join()}</Types>');
    add('_rels/.rels',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>');
    add('xl/workbook.xml',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>${[
      for (var i = 0; i < names.length; i++)
        '<sheet name="${x(names[i].length > 31 ? names[i].substring(0, 31) : names[i])}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'
    ].join()}</sheets></workbook>');
    add('xl/_rels/workbook.xml.rels',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">${[
      for (var i = 0; i < names.length; i++)
        '<Relationship Id="rId${i + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet${i + 1}.xml"/>'
    ].join()}</Relationships>');
    for (var i = 0; i < names.length; i++) {
      final rows = sheets[names[i]]!;
      final sb = StringBuffer(
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>');
      for (var r = 0; r < rows.length; r++) {
        sb.write('<row r="${r + 1}">');
        for (var c = 0; c < rows[r].length; c++) {
          sb.write('<c r="${col(c)}${r + 1}" t="inlineStr"><is><t xml:space="preserve">${x(rows[r][c])}</t></is></c>');
        }
        sb.write('</row>');
      }
      sb.write('</sheetData></worksheet>');
      add('xl/worksheets/sheet${i + 1}.xml', sb.toString());
    }
    // archive 3.x nullable, 4.x non-null döndürür; ikisiyle de uyumlu
    final List<int>? out = ZipEncoder().encode(archive);
    return Uint8List.fromList(out ?? <int>[]);
  }

  static const Map<String, String> exportTypes = {
    T.musteri: 'Müşteriler',
    T.isKaydi: 'İşler',
    T.yakit: 'Yakıt',
    T.personel: 'Personel',
    T.personelOdeme: 'Personel ödemeleri',
    T.bakim: 'Bakım',
    T.kasa: 'Kasa',
    T.alacakBorc: 'Alacak-Borç',
    T.makine: 'Makineler',
  };

  static Future<File> exportAllXlsx() async {
    final sheets = <String, List<List<String>>>{};
    exportTypes.forEach((type, name) {
      final t = table(type);
      if (t.isNotEmpty) sheets[name] = t;
    });
    return writeTemp('yildirim_kayitlar_${_stamp()}.xlsx', toXlsx(sheets));
  }

  static Future<File> exportCsv(String type) async {
    final name = (exportTypes[type] ?? type).replaceAll(' ', '_');
    return writeTemp('${name}_${_stamp()}.csv', toCsv(table(type)));
  }
}
