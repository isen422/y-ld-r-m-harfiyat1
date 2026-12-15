import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/db.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../services/notify.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';

/// Genel kayıt formu: ekleme ve düzenleme
class RecordFormScreen extends StatefulWidget {
  final EntityDef entity;
  final Rec? rec;
  final Map<String, dynamic>? initial;
  const RecordFormScreen(this.entity, {super.key, this.rec, this.initial});

  @override
  State<RecordFormScreen> createState() => _RecordFormScreenState();
}

class _RecordFormScreenState extends State<RecordFormScreen> {
  late Map<String, dynamic> data;

  @override
  void initState() {
    super.initState();
    data = widget.rec != null
        ? Map<String, dynamic>.from(widget.rec!.data)
        : <String, dynamic>{...?widget.initial};
  }

  Future<void> _save() async {
    for (final f in widget.entity.fields) {
      if (f.visibleIf != null && !f.visibleIf!(data)) continue;
      if (f.required && !hasValue(data[f.key])) {
        snack(context, '"${f.label}" alanı zorunludur.');
        return;
      }
      if ((f.type == FT.money || f.type == FT.number || f.type == FT.percent) && hasValue(data[f.key])) {
        final raw = data[f.key];
        final v = raw is String ? parseNum(raw) : toD(raw);
        if (v == null) {
          snack(context, '"${f.label}" geçerli bir sayı değil.');
          return;
        }
        if (v < 0) {
          snack(context, '"${f.label}" negatif olamaz.');
          return;
        }
      }
    }
    // Sayısal alanları sayıya çevirerek kaydet
    final clean = Map<String, dynamic>.from(data);
    for (final f in widget.entity.fields) {
      if ((f.type == FT.money || f.type == FT.number || f.type == FT.percent) && clean.containsKey(f.key)) {
        if (hasValue(clean[f.key])) {
          clean[f.key] = toD(clean[f.key]);
        } else {
          clean.remove(f.key);
        }
      }
    }
    final r = widget.rec ?? Rec(type: widget.entity.type);
    r.data = clean;
    await Db.I.save(r);
    if (widget.entity.type == T.bakim || widget.entity.type == T.yakit) {
      Notify.checkMaintenance();
    }
    if (mounted) Navigator.pop(context, r);
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entity;
    return Scaffold(
      appBar: AppBar(title: Text(widget.rec == null ? 'Yeni ${e.singular}' : '${e.singular} düzenle')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          FormFields(e.fields, data, () => setState(() {})),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('KAYDET')),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}

/// Kayıt ayrıntısı: özet satırları ve düzenle/çoğalt/sil
class RecordDetailScreen extends StatelessWidget {
  final EntityDef entity;
  final Rec rec;
  const RecordDetailScreen(this.entity, this.rec, {super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Db.I.changes,
      builder: (ctx, _, __) {
        final r = Db.I.byId(rec.id);
        if (r == null) return const Scaffold(body: Center(child: Text('Kayıt silindi.')));
        final info = entity.info?.call(r) ?? [];
        return Scaffold(
          appBar: AppBar(title: Text(entity.titleOf(r), overflow: TextOverflow.ellipsis), actions: [
            IconButton(
                icon: const Icon(Icons.edit),
                tooltip: 'Düzenle',
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => RecordFormScreen(entity, rec: r)))),
            IconButton(
                icon: const Icon(Icons.copy),
                tooltip: 'Çoğalt',
                onPressed: () async {
                  await Db.I.duplicate(r);
                  snack(context, 'Kayıt çoğaltıldı.');
                }),
            IconButton(
                icon: const Icon(Icons.delete),
                tooltip: 'Sil',
                onPressed: () async {
                  if (await confirm(context, 'Bu kayıt kalıcı olarak silinecek. Emin misiniz?')) {
                    await Db.I.delete(r);
                    if (context.mounted) Navigator.pop(context);
                  }
                }),
          ]),
          body: ListView(children: [
            if (info.isNotEmpty)
              Section('Özet', [for (final l in info) ResultRow(l.label, l.value, color: l.color)],
                  icon: Icons.analytics),
            Section('Bilgiler', [
              for (final f in entity.fields)
                if (f.type != FT.photos && hasValue(r[f.key]))
                  ResultRow(f.label, _text(f, r[f.key])),
            ], icon: Icons.list_alt),
            for (final f in entity.fields)
              if (f.type == FT.photos && r[f.key] is List && (r[f.key] as List).isNotEmpty)
                Section(f.label, [
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final p in (r[f.key] as List))
                      InkWell(
                        onTap: () => showDialog(
                            context: context,
                            builder: (_) => Dialog(child: InteractiveViewer(child: _photo(p.toString(), 400)))),
                        child: ClipRRect(borderRadius: BorderRadius.circular(8), child: _photo(p.toString(), 96)),
                      )
                  ])
                ], icon: Icons.photo),
            const SizedBox(height: 30),
          ]),
        );
      },
    );
  }

  Widget _photo(String path, double size) {
    return Image(
        image: ResizeImage(FileImage(File(path)), width: 800),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(width: size, height: size, color: Colors.black12, child: const Icon(Icons.broken_image)));
  }

  String _text(FieldDef f, dynamic v) {
    switch (f.type) {
      case FT.money:
        return fmtTL(toD(v));
      case FT.number:
        return '${fmtNum(toD(v))}${f.unit != null ? ' ${f.unit}' : ''}';
      case FT.percent:
        return fmtPct(toD(v));
      case FT.date:
        return fmtDate(parseDate(v));
      case FT.ref:
        return refName(v.toString());
      case FT.multiRef:
        return v is List ? v.map((e) => refName(e.toString())).join(', ') : '';
      case FT.boolean:
        return (v == true || v == 'true') ? 'Evet' : 'Hayır';
      case FT.select:
        return v == 'gelir' ? 'Gelir' : (v == 'gider' ? 'Gider' : v.toString());
      default:
        return v.toString();
    }
  }
}

/// Genel liste ekranı: arama, filtre, ekleme
class RecordListScreen extends StatefulWidget {
  final EntityDef entity;
  final String? title;
  final bool Function(Rec r)? filter;
  final Map<String, dynamic>? initialForNew;
  final List<Widget>? headerWidgets;
  const RecordListScreen(this.entity, {super.key, this.title, this.filter, this.initialForNew, this.headerWidgets});

  @override
  State<RecordListScreen> createState() => _RecordListScreenState();
}

class _RecordListScreenState extends State<RecordListScreen> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final e = widget.entity;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? e.title)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => RecordFormScreen(e, initial: widget.initialForNew))),
        icon: const Icon(Icons.add),
        label: Text('Yeni ${e.singular}'),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: Db.I.changes,
        builder: (ctx, _, __) {
          var list = Db.I.list(e.type).toList();
          if (widget.filter != null) list = list.where(widget.filter!).toList();
          if (e.sort != null) list.sort(e.sort!);
          if (q.isNotEmpty) {
            final ql = q.toLowerCase();
            list = list
                .where((r) =>
                    ('${e.titleOf(r)} ${e.subtitleOf?.call(r) ?? ''}').toLowerCase().contains(ql))
                .toList();
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 90),
            children: [
              ...?widget.headerWidgets,
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                child: TextField(
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Ara...'),
                  onChanged: (s) => setState(() => q = s),
                ),
              ),
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: Text('Kayıt yok. Sağ alttaki düğmeyle ekleyin.')),
                ),
              for (final r in list)
                Card(
                  margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                  child: ListTile(
                    leading: Icon(e.icon),
                    title: Text(e.titleOf(r), style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: e.subtitleOf == null ? null : Text(e.subtitleOf!(r)),
                    trailing: e.trailingValue == null
                        ? null
                        : Text(fmtTL(e.trailingValue!(r)),
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: e.type == T.kasa ? plColor(e.trailingValue!(r)) : null)),
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => RecordDetailScreen(e, r))),
                    onLongPress: () async {
                      if (await confirm(context, '"${e.titleOf(r)}" silinsin mi?')) await Db.I.delete(r);
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
