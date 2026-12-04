import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

  ThemeData _theme(Brightness b) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: accents[s.accent], brightness: b),
      );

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
        home: Shell(s),
      ),
    );
  }
}
