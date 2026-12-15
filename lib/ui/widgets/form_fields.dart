import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/calc/depreciation.dart';
import '../../core/db.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../services/files.dart';
import 'common.dart';

/// Tek bir alan düzenleyici. Değer `data[key]` içinde tutulur.
class FieldEditor extends StatefulWidget {
  final FieldDef def;
  final Map<String, dynamic> data;
  final VoidCallback onChanged;
  const FieldEditor(this.def, this.data, this.onChanged, {super.key});

  @override
  State<FieldEditor> createState() => _FieldEditorState();
}

class _FieldEditorState extends State<FieldEditor> {
  late final TextEditingController _c;

  FieldDef get d => widget.def;
  Map<String, dynamic> get data => widget.data;

  bool get _isText =>
      d.type == FT.text || d.type == FT.multiline || d.type == FT.phone || d.type == FT.number || d.type == FT.money || d.type == FT.percent;

  @override
  void initState() {
    super.initState();
    if (!data.containsKey(d.key) && d.def != null) {
      final v = d.def!();
      if (v != null) data[d.key] = v;
    }
    final v = data[d.key];
    final isNum = d.type == FT.number || d.type == FT.money || d.type == FT.percent;
    _c = TextEditingController(text: isNum ? rawNum(v) : (v?.toString() ?? ''));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String get _label => d.required ? '${d.label} *' : d.label;

  @override
  Widget build(BuildContext context) {
    switch (d.type) {
      case FT.text:
      case FT.multiline:
      case FT.phone:
        return _wrap(TextField(
          controller: _c,
          maxLines: d.type == FT.multiline ? 3 : 1,
          keyboardType: d.type == FT.phone
              ? TextInputType.phone
              : (d.type == FT.multiline ? TextInputType.multiline : TextInputType.text),
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: _label, hintText: d.hint),
          onChanged: (s) {
            data[d.key] = s;
            widget.onChanged();
          },
        ));
      case FT.number:
      case FT.money:
      case FT.percent:
        final suffix = d.type == FT.money ? 'TL' : (d.type == FT.percent ? '%' : d.unit);
        return _wrap(TextField(
          controller: _c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: InputDecoration(labelText: _label, hintText: d.hint, suffixText: suffix),
          onChanged: (s) {
            data[d.key] = s;
            widget.onChanged();
          },
        ));
      case FT.date:
        final cur = parseDate(data[d.key]);
        return _wrap(InkWell(
          onTap: () async {
            final p = await showDatePicker(
              context: context,
              initialDate: cur ?? DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
              locale: const Locale('tr', 'TR'),
            );
            if (p != null) {
              setState(() => data[d.key] = isoDate(p));
              widget.onChanged();
            }
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: _label,
              suffixIcon: cur == null
                  ? const Icon(Icons.calendar_today, size: 18)
                  : IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        setState(() => data.remove(d.key));
                        widget.onChanged();
                      }),
            ),
            child: Text(cur == null ? 'Seçin' : fmtDate(cur)),
          ),
        ));
      case FT.select:
        final opts = d.opts(data);
        var cur = data[d.key]?.toString();
        if (cur != null && !opts.contains(cur)) cur = null;
        return _wrap(DropdownButtonFormField<String>(
          value: cur,
          isExpanded: true,
          decoration: InputDecoration(labelText: _label),
          items: [
            for (final o in opts)
              DropdownMenuItem(value: o, child: Text(_selectLabel(o), overflow: TextOverflow.ellipsis))
          ],
          onChanged: (v) {
            setState(() => data[d.key] = v);
            widget.onChanged();
          },
        ));
      case FT.ref:
        final recs = Db.I.list(d.refType!);
        final ent = entityFor(d.refType!);
        var cur = data[d.key]?.toString();
        if (cur != null && !recs.any((r) => r.id.toString() == cur)) cur = null;
        return _wrap(DropdownButtonFormField<String>(
          value: cur,
          isExpanded: true,
          decoration: InputDecoration(
              labelText: _label,
              helperText: recs.isEmpty ? 'Henüz kayıt yok. Önce ilgili modülden ekleyin.' : null,
              suffixIcon: cur == null
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        setState(() => data.remove(d.key));
                        widget.onChanged();
                      })),
          items: [
            for (final r in recs)
              DropdownMenuItem(
                  value: r.id.toString(),
                  child: Text(ent?.titleOf(r) ?? '#${r.id}', overflow: TextOverflow.ellipsis))
          ],
          onChanged: (v) {
            setState(() => data[d.key] = v);
            widget.onChanged();
          },
        ));
      case FT.multiRef:
        final recs = Db.I.list(d.refType!);
        final ent = entityFor(d.refType!);
        final sel = <String>{...((data[d.key] as List?) ?? const []).map((e) => e.toString())};
        return _wrap(InputDecorator(
          decoration: InputDecoration(labelText: _label),
          child: recs.isEmpty
              ? const Text('Henüz kayıt yok.')
              : Wrap(spacing: 6, children: [
                  for (final r in recs)
                    FilterChip(
                      label: Text(ent?.titleOf(r) ?? '#${r.id}'),
                      selected: sel.contains(r.id.toString()),
                      onSelected: (on) {
                        setState(() {
                          on ? sel.add(r.id.toString()) : sel.remove(r.id.toString());
                          data[d.key] = sel.toList();
                        });
                        widget.onChanged();
                      },
                    )
                ]),
        ));
      case FT.boolean:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(d.label),
          value: data[d.key] == true || data[d.key] == 'true',
          onChanged: (v) {
            setState(() => data[d.key] = v);
            widget.onChanged();
          },
        );
      case FT.photos:
        final list = <String>[...((data[d.key] as List?) ?? const []).map((e) => e.toString())];
        return _wrap(InputDecorator(
          decoration: InputDecoration(labelText: d.label),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final path in list)
                Stack(children: [
                  GestureDetector(
                    onTap: () => showDialog(
                        context: context,
                        builder: (_) => Dialog(child: InteractiveViewer(child: _img(path, 400)))),
                    child: ClipRRect(borderRadius: BorderRadius.circular(8), child: _img(path, 80)),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          list.remove(path);
                          data[d.key] = list;
                        });
                        widget.onChanged();
                      },
                      child: const CircleAvatar(radius: 11, backgroundColor: Colors.red, child: Icon(Icons.close, size: 14, color: Colors.white)),
                    ),
                  ),
                ]),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              OutlinedButton.icon(
                  onPressed: () async {
                    final p = await Files.pickPhoto(camera: true);
                    if (p != null) {
                      setState(() {
                        list.add(p);
                        data[d.key] = list;
                      });
                      widget.onChanged();
                    }
                  },
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Çek')),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                  onPressed: () async {
                    final p = await Files.pickPhoto();
                    if (p != null) {
                      setState(() {
                        list.add(p);
                        data[d.key] = list;
                      });
                      widget.onChanged();
                    }
                  },
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Galeri')),
            ]),
          ]),
        ));
    }
  }

  String _selectLabel(String o) {
    if (o == 'gelir') return 'Gelir';
    if (o == 'gider') return 'Gider';
    if (d.key == 'tur' && machineTypes.containsKey(o)) return machineTypes[o]!;
    if (d.key == 'amortisman_yontem' && depMethodLabels.containsKey(o)) return depMethodLabels[o]!;
    if (d.key == 'amortisman_baz') {
      return o == 'satin' ? 'Satın alma bedeli (tüm ömür)' : 'Güncel piyasa değeri (kalan ömür)';
    }
    if (d.key == 'kar_modu') return o == 'margin' ? 'Satış üzerinden kâr marjı' : 'Maliyet üzerine kâr';
    if (d.key == 'tema') return o == 'acik' ? 'Açık' : (o == 'koyu' ? 'Koyu' : 'Sistem');
    return o;
  }

  Widget _img(String path, double size) {
    final f = File(path);
    if (!f.existsSync()) {
      return Container(width: size, height: size, color: Colors.black12, child: const Icon(Icons.broken_image));
    }
    return Image.file(f, width: size, height: size, fit: BoxFit.cover);
  }

  Widget _wrap(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 10), child: w);
}

/// Alan listesini grup başlıklarıyla birlikte çizer. [visibleIf] koşullarını uygular.
class FormFields extends StatelessWidget {
  final List<FieldDef> fields;
  final Map<String, dynamic> data;
  final VoidCallback onChanged;
  const FormFields(this.fields, this.data, this.onChanged, {super.key});

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (final f in fields) {
      if (f.visibleIf != null && !f.visibleIf!(data)) continue;
      if (f.group != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Text(f.group!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        ));
      }
      children.add(FieldEditor(f, data, onChanged, key: ValueKey('${f.key}')));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}

/// Basit sayısal giriş (hesap ekranlarında kullanılır).
class NumInput extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final VoidCallback? onChanged;
  final String? suffix;
  const NumInput(this.label, this.controller, {super.key, this.onChanged, this.suffix});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: false),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        decoration: InputDecoration(labelText: label, suffixText: suffix),
        onChanged: (_) => onChanged?.call(),
      ),
    );
  }
}
