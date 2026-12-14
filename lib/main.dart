import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'alarm_page.dart';
import 'home_page.dart';
import 'splash_page.dart';
import 'alarm_notifications.dart';

// Same palette as HomePage and RingingScreen
const Color _bg = Color(0xFF0D1117);
const Color _panel = Color(0xFF1A222E);
const Color _line = Color(0xFF2A3544);
const Color _ink = Color(0xFFE8EDF3);
const Color _mute = Color(0xFF93A1B3);
const Color _hot = Color(0xFFFF6B4A);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Light status bar icons on the dark background
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light, // Android
    statusBarBrightness: Brightness.dark, // iOS
    systemNavigationBarColor: _bg,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  await AlarmNotifications.instance.init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _hot,
      brightness: Brightness.dark,
    ).copyWith(
      primary: _hot,
      onPrimary: const Color(0xFF1A0D08),
      surface: _panel,
      onSurface: _ink,
      onSurfaceVariant: _mute,
      outline: _line,
    );

    return MaterialApp(
      title: 'Wakie Walkie',
      debugShowCheckedModeBanner: false,
      // Dark everywhere, so time pickers, dialogs and snackbars match too
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: _bg,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: _ink,
          elevation: 0,
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: _panel,
          contentTextStyle: TextStyle(color: _ink, fontSize: 15),
          behavior: SnackBarBehavior.floating,
        ),
      ),
      initialRoute: '/',
      routes: {
        '/': (_) => const SplashPage(), // splash, then fades into HomePage
      },
      onGenerateRoute: (settings) {
        final name = settings.name ?? '';

        // e.g. /alarm?id=3 opens the alarm page for alarm 3
        if (name.startsWith('/alarm')) {
          final uri = Uri.parse(name);
          final alarmId = int.tryParse(uri.queryParameters['id'] ?? '');

          return MaterialPageRoute(
            settings: settings,
            builder: (_) => AlarmPage(triggeredAlarmId: alarmId),
          );
        }

        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const HomePage(),
        );
      },
    );
  }
}