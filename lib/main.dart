import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'notifications.dart';
import 'shell.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final store = Store(prefs);
  store.onWirdChanged = () => Notifier.schedule(store);
  Notifier.schedule(store);
  runApp(App(store));
}

class App extends StatelessWidget {
  final Store s;
  const App(this.s, {super.key});

  ThemeData _theme(Brightness b) {
    final dark = b == Brightness.dark;
    final cs = ColorScheme.fromSeed(seedColor: accents[s.accent], brightness: b).copyWith(
      surface: dark ? const Color(0xFF0F1617) : const Color(0xFFFBF7EE),
      surfaceContainerHighest: dark ? const Color(0xFF1D2828) : const Color(0xFFF0E8D6),
      surfaceContainer: dark ? const Color(0xFF172122) : const Color(0xFFF6EFDF),
      tertiary: dark ? const Color(0xFFE2C275) : const Color(0xFFB58A2A),
      onTertiary: dark ? const Color(0xFF3A2C00) : Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor: cs.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        centerTitle: true,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cs.surfaceContainer,
        indicatorColor: cs.primaryContainer,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (_, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'المسبحة',
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        themeMode: [ThemeMode.system, ThemeMode.light, ThemeMode.dark][s.themeMode],
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: s.entered ? Shell(s) : LoginPage(s),
      ),
    );
  }
}
