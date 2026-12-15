import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/db.dart';
import 'core/settings.dart';
import 'services/auth.dart';
import 'services/files.dart';
import 'services/notify.dart';
import 'ui/screens/home.dart';
import 'ui/screens/lock_screen.dart';
import 'ui/screens/settings_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? startupError;
  try {
    await Db.I.init();
    await seedSamples();
    await Notify.init();
  } catch (e) {
    startupError = e.toString();
  }
  runApp(App(startupError: startupError));
}

class App extends StatefulWidget {
  final String? startupError;
  const App({super.key, this.startupError});
  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> with WidgetsBindingObserver {
  bool unlocked = false;
  DateTime? pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.startupError == null) {
      unlocked = !Auth.hasPin;
      _afterStart();
    }
  }

  Future<void> _afterStart() async {
    if (S.flag('oto_yedek', true)) await Files.autoBackupIfNeeded();
    await Notify.checkMaintenance();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.startupError != null) return;
    if (state == AppLifecycleState.paused) {
      pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      // 1 dakikadan uzun arka planda kalındıysa PIN tekrar istenir
      if (Auth.hasPin && pausedAt != null && DateTime.now().difference(pausedAt!).inSeconds > 60) {
        setState(() => unlocked = false);
      }
      Notify.checkMaintenance();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.startupError != null) {
      return MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: Text('Veri tabanı açılamadı:\n${widget.startupError}', textAlign: TextAlign.center)),
          ),
        ),
      );
    }
    return ValueListenableBuilder<int>(
      valueListenable: Db.I.changes,
      builder: (ctx, _, __) {
        return MaterialApp(
          title: 'Yıldırım Hafriyat PRO',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: S.themeMode,
          locale: const Locale('tr', 'TR'),
          supportedLocales: const [Locale('tr', 'TR')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: unlocked ? const HomeScreen() : LockScreen(onUnlocked: () => setState(() => unlocked = true)),
        );
      },
    );
  }
}
