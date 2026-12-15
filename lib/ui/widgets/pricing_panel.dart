import 'package:flutter/material.dart';

import '../../core/calc/pricing.dart';
import '../../core/entities.dart';
import '../../core/format.dart';
import '../../core/settings.dart';
import 'common.dart';
import 'form_fields.dart';

/// Maliyetten satış fiyatı üreten panel: kâr oranı (hızlı seçim), kâr modu, KDV,
/// isteğe bağlı iskonto/komisyon/stopaj/tevkifat/diğer kesinti, müşteri fiyatı karşılaştırması.
class PricingPanel extends StatefulWidget {
  final double cost; // KDV hariç maliyet (birim fiyat için birim maliyet)
  final String unitLabel; // örn. "saat", "sefer", "iş"
  final void Function(PricingInput input, PricingResult result)? onResult;
  const PricingPanel({super.key, required this.cost, this.unitLabel = 'birim', this.onResult});

  @override
  State<PricingPanel> createState() => _PricingPanelState();
}

class _PricingPanelState extends State<PricingPanel> {
  late double rate = S.profitRate;
  late ProfitMode mode = S.profitMode;
  final rateC = TextEditingController();
  final vatC = TextEditingController();
  final discC = TextEditingController();
  final commC = TextEditingController();
  final stopC = TextEditingController();
  final tevC = TextEditingController();
  final otherC = TextEditingController();
  final taxC = TextEditingController();
  final custC = TextEditingController();
  bool advanced = false;

  @override
  void initState() {
    super.initState();
    rateC.text = rawNum(rate);
    vatC.text = rawNum(S.vatRate);
    final tax = S.incomeTaxRate;
    if (tax != null) taxC.text = rawNum(tax);
  }

  @override
  void dispose() {
    for (final c in [rateC, vatC, discC, commC, stopC, tevC, otherC, taxC, custC]) {
      c.dispose();
    }
    super.dispose();
  }

  double _v(TextEditingController c) => parseNum(c.text) ?? 0;

  @override
  Widget build(BuildContext context) {
    final cp = parseNum(custC.text);
    final taxText = parseNum(taxC.text);
    final input = PricingInput(
      cost: widget.cost,
      profitRate: _v(rateC),
      mode: mode,
      vatRate: vatC.text.trim().isEmpty ? 0 : _v(vatC),
      discountRate: _v(discC),
      commissionRate: _v(commC),
      incomeWithholdingRate: _v(stopC),
      vatWithholdingRate: _v(tevC),
      otherDeductions: _v(otherC),
      incomeTaxRate: (taxText != null && taxText > 0) ? taxText : null,
      customerPrice: cp,
    );
    final r = calcPricing(input);
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onResult?.call(input, r));

    return Column(children: [
      Section('Kâr ve fiyatlandırma', [
        const Text('Hızlı kâr oranı seçimi', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final q in quickProfitRates)
            ChoiceChip(
              label: Text('%${q.toInt()}'),
              selected: _v(rateC) == q,
              onSelected: (_) => setState(() => rateC.text = rawNum(q)),
            )
        ]),
        const SizedBox(height: 10),
        SegmentedButton<ProfitMode>(
          segments: const [
            ButtonSegment(value: ProfitMode.markup, label: Text('Maliyet üzerine kâr', style: TextStyle(fontSize: 12))),
            ButtonSegment(value: ProfitMode.margin, label: Text('Satış üzerinden marj', style: TextStyle(fontSize: 12))),
          ],
          selected: {mode},
          onSelectionChanged: (s) => setState(() => mode = s.first),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: NumInput('Kâr oranı / marjı', rateC, suffix: '%', onChanged: () => setState(() {}))),
          const SizedBox(width: 10),
          Expanded(child: NumInput('KDV oranı', vatC, suffix: '%', onChanged: () => setState(() {}))),
        ]),
        Text(
            mode == ProfitMode.markup
                ? 'Fiyat = Maliyet × (1 + kâr oranı)'
                : 'Fiyat = Maliyet ÷ (1 − kâr marjı)',
            style: const TextStyle(fontSize: 11)),
        TextButton.icon(
          onPressed: () => setState(() => advanced = !advanced),
          icon: Icon(advanced ? Icons.expand_less : Icons.expand_more),
          label: const Text('İskonto, komisyon, stopaj, tevkifat, vergi'),
        ),
        if (advanced) ...[
          Row(children: [
            Expanded(child: NumInput('İskonto', discC, suffix: '%', onChanged: () => setState(() {}))),
            const SizedBox(width: 10),
            Expanded(child: NumInput('Komisyon', commC, suffix: '%', onChanged: () => setState(() {}))),
          ]),
          Row(children: [
            Expanded(child: NumInput('Stopaj', stopC, suffix: '%', onChanged: () => setState(() {}))),
            const SizedBox(width: 10),
            Expanded(child: NumInput('KDV tevkifatı', tevC, suffix: '%', onChanged: () => setState(() {}))),
          ]),
          NumInput('Diğer kesintiler', otherC, suffix: 'TL', onChanged: () => setState(() {})),
          NumInput('Gelir / kurumlar vergisi oranı (boşsa vergi sonrası kâr hesaplanmaz)', taxC,
              suffix: '%', onChanged: () => setState(() {})),
        ],
      ], icon: Icons.percent),
      Section('Fiyat sonucu (${widget.unitLabel} başına)', [
        ResultRow('Maliyet (KDV hariç)', fmtTL(r.cost)),
        ResultRow('Satış fiyatı (KDV hariç)', fmtTL(r.listPrice), big: true),
        if (r.discountAmount > 0) ResultRow('İskonto', '-${fmtTL(r.discountAmount)}'),
        if (r.discountAmount > 0) ResultRow('İskontolu net fiyat', fmtTL(r.netPrice)),
        ResultRow('KDV tutarı', fmtTL(r.vatAmount), note: 'KDV işletme kârı değildir'),
        ResultRow('KDV dahil fiyat', fmtTL(r.grossPrice), big: true),
        if (r.vatWithholding > 0) ResultRow('Tevkifat (alıcı öder)', '-${fmtTL(r.vatWithholding)}'),
        if (r.incomeWithholding > 0) ResultRow('Stopaj', '-${fmtTL(r.incomeWithholding)}'),
        if (r.commission > 0) ResultRow('Komisyon', '-${fmtTL(r.commission)}'),
        if (r.otherDeductions > 0) ResultRow('Diğer kesinti', '-${fmtTL(r.otherDeductions)}'),
        if (r.expectedCollection != r.grossPrice) ResultRow('Tahsil edilecek tutar', fmtTL(r.expectedCollection)),
        const Divider(),
        ResultRow('İşletme kârı (KDV hariç)', fmtTL(r.operatingProfit),
            big: true, color: pnColor(r.operatingProfit)),
        ResultRow('Maliyet üzerine kâr', fmtPct(r.profitOnCostPct)),
        ResultRow('Satış üzerinden marj', fmtPct(r.profitMarginPct)),
        if (r.afterTaxProfit != null)
          ResultRow('Vergi sonrası net kâr', fmtTL(r.afterTaxProfit), color: pnColor(r.afterTaxProfit!)),
        if (r.afterTaxProfit == null)
          const Text('Vergi sonrası net kâr için vergi oranı girilmedi, hesaplanmadı.', style: TextStyle(fontSize: 11)),
      ], icon: Icons.price_check),
      Section('Müşterinin teklifi', [
        NumInput('Müşterinin teklif ettiği fiyat (KDV hariç)', custC, suffix: 'TL', onChanged: () => setState(() {})),
        if (r.customerProfit != null) ...[
          ResultRow(r.customerProfit! >= 0 ? 'KÂRLI' : 'ZARAR', fmtTL(r.customerProfit),
              big: true, color: pnColor(r.customerProfit!)),
          ResultRow('Kâr marjı', fmtPct(r.customerMarginPct), color: pnColor(r.customerProfit!)),
          ResultRow('Önerilen fiyattan fark', fmtTL(cp! - r.listPrice), color: pnColor(cp! - r.listPrice)),
        ],
      ], icon: Icons.handshake),
      WarnBox(r.warnings),
    ]);
  }
}
