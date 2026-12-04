import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/auth_service.dart';
import 'core/config.dart';
import 'core/database/local_db.dart';
import 'core/i18n.dart';
import 'core/sync/sync_service.dart';
import 'core/theme.dart';
import 'screens/blocked_screen.dart';
import 'screens/home_shell.dart';
import 'screens/lock_screen.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  await Hive.openBox('settings');
  loadLang();

  if (AppConfig.supabaseUrl.isEmpty || AppConfig.supabaseAnonKey.isEmpty) {
    runApp(const MaterialApp(
        home: Scaffold(body: Center(child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Supabase keys build me nahi daali gayi. GitHub Secrets check karein.')))))); 
    return;
  }

  await Supabase.initialize(url: AppConfig.supabaseUrl, anonKey: AppConfig.supabaseAnonKey);
  await LocalDb.instance.db;
  await SyncService.instance.start();

  // APP KHULTE HI: net hai to pehle sync (max 6 sec), phir data dikhao
  if (SyncService.instance.isOnline.value && AuthService.user != null) {
    await Future.wait([
      AuthService.refreshProfile(),
      SyncService.instance.syncNow(),
    ]).timeout(const Duration(seconds: 6), onTimeout: () => []);
  }

  runApp(const DgKhataApp());
}

class DgKhataApp extends StatelessWidget {
  const DgKhataApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLang,
      builder: (_, lang, __) => MaterialApp(
        key: ValueKey(lang), // zubaan badalte hi poori app dobara banti hai
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: Locale(lang),
        supportedLocales: const [Locale('en'), Locale('ur')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const AppRoot(),
      ),
    );
  }
}

/// Decide karta hai kaunsi screen dikhani hai: Login -> Blocked -> PIN Lock -> Home
class AppRoot extends StatefulWidget {
  const AppRoot({super.key});
  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  static bool _unlocked = false; // language badalne par dobara PIN na maange
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _sub = Supabase.instance.client.auth.onAuthStateChange.listen((e) async {
      if (e.event == AuthChangeEvent.signedIn) {
        await AuthService.afterLogin();
        unawaited(SyncService.instance.syncNow());
      }
      if (e.event == AuthChangeEvent.signedOut) _unlocked = false;
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AuthService.user == null) return const LoginScreen();
    if (AuthService.isBlocked) return const BlockedScreen();
    if (AuthService.pinEnabled && !_unlocked) {
      return LockScreen(onUnlocked: () => setState(() => _unlocked = true));
    }
    return const HomeShell();
  }
}
