import 'db.dart';
import 'entities.dart';
import 'format.dart';
import 'models.dart';
import 'settings.dart';

class MaintAlert {
  final Rec machine;
  final Rec maint;
  final String message;
  final bool overdue;
  const MaintAlert(this.machine, this.maint, this.message, this.overdue);
}

/// Makinenin bilinen en güncel sayacı (saat veya km): profil, yakıt ve bakım kayıtlarından en büyüğü.
double currentReading(Rec machine) {
  final truck = isTruckType(machine.s('tur'));
  var v = truck ? machine.n('guncel_km') : machine.n('guncel_saat');
  final id = machine.id.toString();
  for (final f in Db.I.list(T.yakit)) {
    if (f.s('makine_id') != id) continue;
    final r = truck ? f.n('sayac_km') : f.n('sayac_saat');
    if (r > v) v = r;
  }
  for (final m in Db.I.list(T.bakim)) {
    if (m.s('makine_id') != id) continue;
    if (m.n('sayac') > v) v = m.n('sayac');
  }
  return v;
}

/// Yaklaşan / geçmiş bakımlar. Her makine için en son girilen "sonraki bakım" bilgisi esas alınır.
List<MaintAlert> maintenanceAlerts({DateTime? now}) {
  final today = now ?? DateTime.now();
  final thrHour = S.n('bakim_esik_saat', 25);
  final thrKm = S.n('bakim_esik_km', 1000);
  final thrDays = S.n('bakim_esik_gun', 7);
  final out = <MaintAlert>[];
  for (final mc in Db.I.list(T.makine)) {
    final truck = isTruckType(mc.s('tur'));
    final recs = Db.I.list(T.bakim).where((b) => b.s('makine_id') == mc.id.toString()).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    // Her işlem türü için en son kayıt
    final seen = <String>{};
    for (final b in recs) {
      final t = b.s('tur');
      if (seen.contains(t)) continue;
      seen.add(t);
      final unit = truck ? 'km' : 'saat';
      if (b.n('sonraki_sayac') > 0) {
        final cur = currentReading(mc);
        final left = b.n('sonraki_sayac') - cur;
        final thr = truck ? thrKm : thrHour;
        if (left <= thr) {
          out.add(MaintAlert(
              mc,
              b,
              left <= 0
                  ? '${machineName(mc)}: $t zamanı ${fmtNum(-left, decimals: 0)} $unit geçti'
                  : '${machineName(mc)}: $t için ${fmtNum(left, decimals: 0)} $unit kaldı',
              left <= 0));
          continue;
        }
      }
      final nd = b.d('sonraki_tarih');
      if (nd != null) {
        final days = DateTime(nd.year, nd.month, nd.day)
            .difference(DateTime(today.year, today.month, today.day))
            .inDays;
        if (days <= thrDays) {
          out.add(MaintAlert(
              mc,
              b,
              days < 0
                  ? '${machineName(mc)}: $t tarihi ${-days} gün geçti'
                  : '${machineName(mc)}: $t için $days gün kaldı (${fmtDate(nd)})',
              days < 0));
        }
      }
    }
  }
  out.sort((a, b) => (b.overdue ? 1 : 0) - (a.overdue ? 1 : 0));
  return out;
}
