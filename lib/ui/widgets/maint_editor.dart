import 'package:flutter/material.dart';

import '../../core/calc/maintenance.dart';
import '../../core/entities.dart';
import 'common.dart';
import 'form_fields.dart';

/// Bakım kalemleri editörü: her kalem için bedel, adet ve değişim periyodu (saat / km / ay).
class MaintEditor extends StatefulWidget {
  final Map<String, dynamic> data;
  final VoidCallback onChanged;
  final bool truck;
  const MaintEditor(this.data, this.onChanged, {super.key, this.truck = false});

  @override
  State<MaintEditor> createState() => _MaintEditorState();
}

class _MaintEditorState extends State<MaintEditor> {
  List<Map<String, dynamic>> get items {
    var l = widget.data['bakim_kalemleri'];
    if (l is! List) {
      l = <Map<String, dynamic>>[];
      widget.data['bakim_kalemleri'] = l;
    }
    return (l as List).map((e) => e as Map<String, dynamic>).toList();
  }

  void _commit(List<Map<String, dynamic>> l) {
    widget.data['bakim_kalemleri'] = l;
    widget.onChanged();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = items;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Her kalem için bedel ve değişim periyodunu girin. Periyodu boş bırakılan kalem maliyete eklenmez ve uyarı verilir.',
          style: TextStyle(fontSize: 12)),
      const SizedBox(height: 8),
      for (var i = 0; i < l.length; i++)
        _ItemRow(
          key: ObjectKey(l[i]),
          item: l[i],
          onChanged: () {
            widget.onChanged();
          },
          onDelete: () {
            final nl = [...l]..removeAt(i);
            _commit(nl);
          },
        ),
      Row(children: [
        OutlinedButton.icon(
          onPressed: () => _commit([
            ...l,
            {'ad': 'Yeni kalem', 'tutar': '', 'adet': 1, 'periyot': '', 'birim': widget.truck ? 'km' : 'saat'}
          ]),
          icon: const Icon(Icons.add),
          label: const Text('Kalem ekle'),
        ),
        const SizedBox(width: 8),
        if (l.isEmpty)
          OutlinedButton(
            onPressed: () => _commit((widget.truck ? defaultTruckMaint() : defaultMachineMaint())
                .map((e) => Map<String, dynamic>.from(e))
                .toList()),
            child: const Text('Varsayılan kalemler'),
          ),
      ]),
    ]);
  }
}

class _ItemRow extends StatefulWidget {
  final Map<String, dynamic> item;
  final VoidCallback onChanged;
  final VoidCallback onDelete;
  const _ItemRow({super.key, required this.item, required this.onChanged, required this.onDelete});

  @override
  State<_ItemRow> createState() => _ItemRowState();
}

class _ItemRowState extends State<_ItemRow> {
  late final TextEditingController name, cost, qty, period;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.item['ad']?.toString() ?? '');
    cost = TextEditingController(text: rawNum(widget.item['tutar']));
    qty = TextEditingController(text: rawNum(widget.item['adet']));
    period = TextEditingController(text: rawNum(widget.item['periyot']));
  }

  @override
  void dispose() {
    name.dispose();
    cost.dispose();
    qty.dispose();
    period.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.item['birim']?.toString() ?? 'saat';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor), borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Row(children: [
          Expanded(
              child: TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Kalem adı'),
            onChanged: (s) {
              widget.item['ad'] = s;
              widget.onChanged();
            },
          )),
          IconButton(onPressed: widget.onDelete, icon: const Icon(Icons.delete_outline, color: Colors.red)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
              child: NumInput('Birim bedel', cost, suffix: 'TL', onChanged: () {
            widget.item['tutar'] = cost.text;
            widget.onChanged();
          })),
          const SizedBox(width: 8),
          SizedBox(
              width: 70,
              child: NumInput('Adet', qty, onChanged: () {
                widget.item['adet'] = qty.text;
                widget.onChanged();
              })),
        ]),
        Row(children: [
          Expanded(
              child: NumInput('Değişim periyodu', period, onChanged: () {
            widget.item['periyot'] = period.text;
            widget.onChanged();
          })),
          const SizedBox(width: 8),
          SizedBox(
            width: 110,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DropdownButtonFormField<String>(
                value: ['saat', 'km', 'ay'].contains(unit) ? unit : 'saat',
                decoration: const InputDecoration(labelText: 'Birim'),
                items: const [
                  DropdownMenuItem(value: 'saat', child: Text('saat')),
                  DropdownMenuItem(value: 'km', child: Text('km')),
                  DropdownMenuItem(value: 'ay', child: Text('ay')),
                ],
                onChanged: (v) {
                  setState(() => widget.item['birim'] = v);
                  widget.onChanged();
                },
              ),
            ),
          ),
        ]),
      ]),
    );
  }
}
