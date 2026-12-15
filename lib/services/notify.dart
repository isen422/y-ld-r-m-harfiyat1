import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/maint_alerts.dart';

/// Bakım bildirimleri. Uygulama açıldığında ve bakım/yakıt kaydı eklendiğinde
/// kontrol edilir; yaklaşan bakım varsa telefon bildirimi gösterilir.
class Notify {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static final Set<String> _shown = {};

  static Future<void> init() async {
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _plugin.initialize(const InitializationSettings(android: android));
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  static Future<void> requestPermission() async {
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}
  }

  static Future<void> checkMaintenance() async {
    if (!_ready) return;
    final alerts = maintenanceAlerts();
    var id = 100;
    for (final a in alerts) {
      if (_shown.contains(a.message)) continue;
      _shown.add(a.message);
      try {
        await _plugin.show(
          id++,
          a.overdue ? 'Bakım zamanı geçti' : 'Bakım zamanı yaklaşıyor',
          a.message,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'bakim',
              'Bakım hatırlatmaları',
              channelDescription: 'Yaklaşan ve geciken bakım bildirimleri',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
        );
      } catch (_) {}
      if (id > 120) break;
    }
  }
}
