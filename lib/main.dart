import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'notifications.dart';
import 'shell.dart';
import 'wood.dart';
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
    final wood = s.look == 1;
    final acc = s.accents[s.accent];
    final base = ColorScheme.fromSeed(seedColor: acc, brightness: b);
    final ColorScheme cs;
    if (wood) {
      cs = base.copyWith(
        primary: dark ? const Color(0xFFD9B084) : acc,
        onPrimary: dark ? const Color(0xFF2B1B0E) : const Color(0xFFFFF6E6),
        primaryContainer: dark ? const Color(0xFF4A3524) : const Color(0xFFE6CDA8),
        onPrimaryContainer: dark ? const Color(0xFFF3E2C8) : const Color(0xFF3A2410),
        secondaryContainer: dark ? const Color(0xFF3F3122) : const Color(0xFFEAD9BC),
        onSecondaryContainer: dark ? const Color(0xFFEBDCC4) : const Color(0xFF3B2B1A),
        tertiary: dark ? const Color(0xFFE0BE7A) : const Color(0xFFA77A2C),
        onTertiary: dark ? const Color(0xFF3A2A06) : Colors.white,
        surface: dark ? const Color(0xFF1F1610) : const Color(0xFFEBDCC3),
        onSurface: dark ? const Color(0xFFEFE2CE) : const Color(0xFF2E2117),
        onSurfaceVariant: dark ? const Color(0xFFC9B79C) : const Color(0xFF5E4A38),
        surfaceContainerLow: dark ? const Color(0xFF271C14) : const Color(0xFFEFE2CB),
        surfaceContainer: dark ? const Color(0xFF2B2018) : const Color(0xFFE2CFB0),
        surfaceContainerHigh: dark ? const Color(0xFF3A2C20) : const Color(0xFFF2E6D0),
        surfaceContainerHighest: dark ? const Color(0xFF34271C) : const Color(0xFFF6ECDA),
        outline: dark ? const Color(0xFF8C7556) : const Color(0xFF8A7050),
        outlineVariant: dark ? const Color(0xFF5E4932) : const Color(0xFFC7AF8A),
      );
    } else {
      cs = base.copyWith(
        surface: dark ? const Color(0xFF0F1617) : const Color(0xFFFBF7EE),
        surfaceContainerHighest: dark ? const Color(0xFF1D2828) : const Color(0xFFF0E8D6),
        surfaceContainer: dark ? const Color(0xFF172122) : const Color(0xFFF6EFDF),
        tertiary: dark ? const Color(0xFFE2C275) : const Color(0xFFB58A2A),
        onTertiary: dark ? const Color(0xFF3A2C00) : Colors.white,
      );
    }
    final bar = wood
        ? (dark ? const Color(0xFF2B1D12) : Color.alphaBlend(Colors.black.withAlpha(60), acc))
        : cs.surface;
    const cream = Color(0xFFF6E9D2);
    final fg = wood ? cream : cs.onSurface;
    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor: cs.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: bar,
        foregroundColor: fg,
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: (wood || dark) ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      navigationBarTheme: wood
          ? NavigationBarThemeData(
              backgroundColor: bar,
              surfaceTintColor: Colors.transparent,
              indicatorColor: cs.tertiary.withAlpha(110),
              iconTheme: const WidgetStatePropertyAll(IconThemeData(color: cream)),
              labelTextStyle: const WidgetStatePropertyAll(
                  TextStyle(color: cream, fontSize: 12, fontWeight: FontWeight.w600)),
            )
          : NavigationBarThemeData(
              backgroundColor: cs.surfaceContainer,
              surfaceTintColor: Colors.transparent,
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
        builder: (context, child) => s.look == 1
            ? WoodOverlay(child: child ?? const SizedBox.shrink())
            : (child ?? const SizedBox.shrink()),
        home: s.entered ? Shell(s) : LoginPage(s),
      ),
    );
  }
}
