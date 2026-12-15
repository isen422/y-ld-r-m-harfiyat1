import 'calc_util.dart';

/// Kâr hesaplama yöntemi
enum ProfitMode {
  /// Maliyet üzerine kâr: Fiyat = Maliyet × (1 + oran)
  markup,

  /// Satış üzerinden kâr marjı: Fiyat = Maliyet ÷ (1 − marj)
  margin,
}

ProfitMode profitModeFrom(String? s) =>
    s == 'margin' ? ProfitMode.margin : ProfitMode.markup;

String profitModeKey(ProfitMode m) => m == ProfitMode.margin ? 'margin' : 'markup';

const List<double> quickProfitRates = [5, 10, 15, 20, 25, 30, 40, 50, 75, 100];

/// Maliyetten KDV hariç satış fiyatı hesaplar.
/// Marj ≥ %100 ise null döner (hesaplanamaz).
double? priceFromCost(double cost, double ratePct, ProfitMode mode) {
  final r = ratePct / 100.0;
  if (mode == ProfitMode.markup) return cost * (1 + r);
  if (r >= 1) return null;
  return cost / (1 - r);
}

class PricingInput {
  final double cost; // KDV hariç toplam maliyet
  final double profitRate; // %
  final ProfitMode mode;
  final double vatRate; // % (ör. 20)
  final double discountRate; // % iskonto (satış fiyatından)
  final double commissionRate; // % komisyon (iskontolu net satıştan)
  final double incomeWithholdingRate; // % stopaj (KDV hariç tutar üzerinden)
  final double vatWithholdingRate; // % tevkifat oranı: KDV'nin yüzde kaçı alıcıca kesilir (2/10 => 20)
  final double otherDeductions; // TL, diğer kesintiler
  final double? incomeTaxRate; // % gelir/kurumlar vergisi; null => vergi sonrası kâr hesaplanmaz
  final double? customerPrice; // Müşterinin teklif ettiği KDV hariç fiyat

  const PricingInput({
    required this.cost,
    this.profitRate = 0,
    this.mode = ProfitMode.markup,
    this.vatRate = 20,
    this.discountRate = 0,
    this.commissionRate = 0,
    this.incomeWithholdingRate = 0,
    this.vatWithholdingRate = 0,
    this.otherDeductions = 0,
    this.incomeTaxRate,
    this.customerPrice,
  });
}

class PricingResult {
  final double cost;
  final double listPrice; // iskonto öncesi KDV hariç fiyat
  final double discountAmount;
  final double netPrice; // iskonto sonrası KDV hariç fiyat
  final double vatAmount;
  final double grossPrice; // KDV dahil
  final double vatWithholding; // alıcının keseceği KDV (tevkifat)
  final double incomeWithholding; // stopaj
  final double commission;
  final double otherDeductions;
  final double expectedCollection; // tahsil edilecek nakit
  final double operatingProfit; // KDV hariç, vergi öncesi işletme kârı
  final double profitOnCostPct;
  final double profitMarginPct;
  final double? afterTaxProfit;
  final double? customerProfit; // müşteri fiyatıyla kâr/zarar
  final double? customerMarginPct;
  final List<String> warnings;

  const PricingResult({
    required this.cost,
    required this.listPrice,
    required this.discountAmount,
    required this.netPrice,
    required this.vatAmount,
    required this.grossPrice,
    required this.vatWithholding,
    required this.incomeWithholding,
    required this.commission,
    required this.otherDeductions,
    required this.expectedCollection,
    required this.operatingProfit,
    required this.profitOnCostPct,
    required this.profitMarginPct,
    required this.afterTaxProfit,
    required this.customerProfit,
    required this.customerMarginPct,
    required this.warnings,
  });

  bool get isProfitable => operatingProfit >= 0;
}

/// Fiyatlandırma hesabı.
/// KDV işletme kârı DEĞİLDİR; kâr KDV hariç tutarlar üzerinden hesaplanır.
/// Stopaj bir gider değil, peşin ödenen vergidir: kârı azaltmaz, tahsilatı azaltır.
PricingResult calcPricing(PricingInput i) {
  final w = Warnings();
  double clampPct(double v, String label) {
    if (v < 0) {
      w.add('$label negatif olamaz, 0 kabul edildi.');
      return 0;
    }
    if (v > 100) {
      w.add('$label %100\'den büyük olamaz, %100 kabul edildi.');
      return 100;
    }
    return v;
  }

  final cost = i.cost < 0 ? 0.0 : i.cost;
  if (i.cost < 0) w.add('Maliyet negatif olamaz.');
  final rate = i.profitRate < 0 ? 0.0 : i.profitRate;
  var list = priceFromCost(cost, rate, i.mode);
  if (list == null) {
    w.add('Satış üzerinden kâr marjı %100 veya daha büyük olamaz. Fiyat maliyete eşit alındı.');
    list = cost;
  }
  final disc = clampPct(i.discountRate, 'İskonto oranı');
  final comm = clampPct(i.commissionRate, 'Komisyon oranı');
  final stop = clampPct(i.incomeWithholdingRate, 'Stopaj oranı');
  final tev = clampPct(i.vatWithholdingRate, 'Tevkifat oranı');
  final vat = i.vatRate < 0 ? 0.0 : i.vatRate;

  final discountAmount = list * disc / 100;
  final net = list - discountAmount;
  final vatAmount = net * vat / 100;
  final gross = net + vatAmount;
  final vatWh = vatAmount * tev / 100;
  final incWh = net * stop / 100;
  final commission = net * comm / 100;
  final other = i.otherDeductions < 0 ? 0.0 : i.otherDeductions;
  final collection = gross - vatWh - incWh - commission - other;
  final profit = net - commission - other - cost;

  double? afterTax;
  if (i.incomeTaxRate != null && i.incomeTaxRate! > 0) {
    final t = clampPct(i.incomeTaxRate!, 'Vergi oranı');
    afterTax = profit > 0 ? profit * (1 - t / 100) : profit;
  }

  double? custProfit;
  double? custMargin;
  if (i.customerPrice != null && i.customerPrice! > 0) {
    final cp = i.customerPrice!;
    final cpComm = cp * comm / 100;
    custProfit = cp - cpComm - other - cost;
    custMargin = sdiv(custProfit, cp) * 100;
  }

  return PricingResult(
    cost: cost,
    listPrice: list,
    discountAmount: discountAmount,
    netPrice: net,
    vatAmount: vatAmount,
    grossPrice: gross,
    vatWithholding: vatWh,
    incomeWithholding: incWh,
    commission: commission,
    otherDeductions: other,
    expectedCollection: collection,
    operatingProfit: profit,
    profitOnCostPct: sdiv(profit, cost) * 100,
    profitMarginPct: sdiv(profit, net) * 100,
    afterTaxProfit: afterTax,
    customerProfit: custProfit,
    customerMarginPct: custMargin,
    warnings: w.items,
  );
}

/// KDV ekle: net -> brüt
double addVat(double net, double ratePct) => net * (1 + ratePct / 100);

/// KDV çıkar: brüt -> net
double removeVat(double gross, double ratePct) => gross / (1 + ratePct / 100);
