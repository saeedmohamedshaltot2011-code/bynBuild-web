import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

const walnut = Color(0xFF5A3A22), gold = Color(0xFFB98F4A), cream = Color(0xFFF6EBD8);

const dhikrs = ['سبحان الله', 'الحمد لله', 'الله أكبر', 'لا إله إلا الله', 'أستغفر الله',
  'لا حول ولا قوة إلا بالله', 'سبحان الله وبحمده', 'سبحان الله العظيم', 'اللهم صل وسلم على نبينا محمد'];

const adhkar = <String, List<(String, int)>>{
  'أذكار الصباح': [('أصبحنا وأصبح الملك لله، والحمد لله', 1), ('اللهم بك أصبحنا، وبك أمسينا، وبك نحيا، وبك نموت، وإليك النشور', 1),
    ('بسم الله الذي لا يضر مع اسمه شيء في الأرض ولا في السماء وهو السميع العليم', 3), ('رضيت بالله ربًا، وبالإسلام دينًا، وبمحمد صلى الله عليه وسلم نبيًا', 3), ('سبحان الله وبحمده', 100)],
  'أذكار المساء': [('أمسينا وأمسى الملك لله، والحمد لله', 1), ('اللهم بك أمسينا، وبك أصبحنا، وبك نحيا، وبك نموت، وإليك المصير', 1),
    ('أعوذ بكلمات الله التامات من شر ما خلق', 3), ('بسم الله الذي لا يضر مع اسمه شيء في الأرض ولا في السماء وهو السميع العليم', 3), ('سبحان الله وبحمده', 100)],
  'أذكار النوم': [('باسمك اللهم أموت وأحيا', 1), ('اللهم قني عذابك يوم تبعث عبادك', 3), ('سبحان الله', 33), ('الحمد لله', 33), ('الله أكبر', 34)],
};

String dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

class Store extends ChangeNotifier {
  Store(this.p) {
    count = p.getInt('count') ?? 0;
    goal = p.getInt('goal') ?? 100;
    dhikr = p.getString('dhikr') ?? dhikrs.first;
    name = p.getString('name') ?? '';
    haptic = p.getBool('haptic') ?? true;
    sound = p.getBool('sound') ?? true;
    dark = p.getBool('dark') ?? false;
    days = Map<String, int>.from(jsonDecode(p.getString('days') ?? '{}') as Map);
  }
  final SharedPreferences p;
  late int count, goal;
  late String dhikr, name;
  late bool haptic, sound, dark;
  late Map<String, int> days;

  int get today => days[dayKey(DateTime.now())] ?? 0;
  int get total => days.values.fold(0, (a, b) => a + b);

  void update(VoidCallback f) {
    f();
    p.setInt('count', count);
    p.setInt('goal', goal);
    p.setString('dhikr', dhikr);
    p.setString('name', name);
    p.setBool('haptic', haptic);
    p.setBool('sound', sound);
    p.setBool('dark', dark);
    p.setString('days', jsonEncode(days));
    notifyListeners();
  }

  void feedback(bool done) {
    if (haptic) done ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
    if (sound) SystemSound.play(done ? SystemSoundType.alert : SystemSoundType.click);
  }

  void tap([int step = 1]) {
    if (step < 0 && (count == 0 || today == 0)) return;
    update(() {
      count += step;
      days[dayKey(DateTime.now())] = today + step;
    });
    if (step > 0) feedback(count % 33 == 0 || today == goal);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(App(Store(await SharedPreferences.getInstance())));
}

class App extends StatelessWidget {
  const App(this.s, {super.key});
  final Store s;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (_, __) {
          final base = ColorScheme.fromSeed(seedColor: walnut, brightness: s.dark ? Brightness.dark : Brightness.light);
          final cs = s.dark ? base : base.copyWith(primary: walnut, surface: const Color(0xFFF6F0E4), onSurface: const Color(0xFF3A2616));
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData(colorScheme: cs, scaffoldBackgroundColor: cs.surface,
                appBarTheme: AppBarTheme(centerTitle: true, backgroundColor: cs.surface)),
            home: Shell(s),
          );
        },
      );
}

class Shell extends StatefulWidget {
  const Shell(this.s, {super.key});
  final Store s;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.s,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: Text(['سبحة', 'الإحصائيات', 'حسابي'][tab], style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold))),
          body: [home(context), stats(context), account(context)][tab],
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home), label: 'الرئيسية'),
              NavigationDestination(icon: Icon(Icons.bar_chart), label: 'الإحصائيات'),
              NavigationDestination(icon: Icon(Icons.person_outline), label: 'حسابي'),
            ],
          ),
        ),
      );

  Widget card(Widget child, {VoidCallback? onTap}) => Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: gold.withAlpha(150))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.all(14), child: child)),
      );

  Widget home(BuildContext context) {
    final s = widget.s;
    final size = min(MediaQuery.of(context).size.width * 0.74, 320.0);
    return ListView(padding: const EdgeInsets.all(16), children: [
      card(Text(s.dhikr, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22)), onTap: pickDhikr),
      const SizedBox(height: 16),
      Center(
        child: GestureDetector(
          onTap: s.tap,
          child: SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: Wood(),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('${s.count}', style: TextStyle(fontSize: size * 0.3, height: 1.1, color: cream, fontFamily: 'serif')),
                const Text('العدد الحالي', style: TextStyle(fontSize: 18, color: cream)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 8),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: gold)),
                  child: const Text('تسبيح', style: TextStyle(fontSize: 22, color: cream)),
                ),
              ]),
            ),
          ),
        ),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        TextButton.icon(onPressed: () => s.tap(-1), icon: const Icon(Icons.undo), label: const Text('تراجع')),
        TextButton.icon(onPressed: () => s.update(() => s.count = 0), icon: const Icon(Icons.restart_alt), label: const Text('تصفير العداد')),
      ]),
      Row(children: [
        for (final (i, k) in adhkar.keys.indexed)
          Expanded(
            child: card(
              Column(children: [
                Icon([Icons.wb_sunny_outlined, Icons.nights_stay_outlined, Icons.bedtime_outlined][i], size: 30),
                const SizedBox(height: 6),
                Text(k, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
              ]),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Adhkar(s, k))),
            ),
          ),
      ]),
      goalCard(),
    ]);
  }

  Widget goalCard() {
    final s = widget.s;
    return card(
      Column(children: [
        Text('الهدف اليومي: ${s.goal}  (${s.today} / ${s.goal})'),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: min(1.0, s.today / s.goal), minHeight: 8, color: walnut, borderRadius: BorderRadius.circular(8)),
      ]),
      onTap: () => showDialog(
        context: context,
        builder: (ctx) => SimpleDialog(title: const Text('الهدف اليومي'), children: [
          for (final g in [33, 100, 300, 500, 1000])
            SimpleDialogOption(
              onPressed: () {
                s.update(() => s.goal = g);
                Navigator.pop(ctx);
              },
              child: Text('$g'),
            ),
        ]),
      ),
    );
  }

  void pickDhikr() => showModalBottomSheet(
        context: context,
        builder: (ctx) => ListView(children: [
          for (final d in dhikrs)
            ListTile(
              title: Text(d),
              selected: d == widget.s.dhikr,
              onTap: () {
                widget.s.update(() {
                  widget.s.dhikr = d;
                  widget.s.count = 0;
                });
                Navigator.pop(ctx);
              },
            ),
        ]),
      );

  Widget stats(BuildContext context) {
    final s = widget.s;
    final now = DateTime.now();
    final week = [for (var i = 0; i < 7; i++) DateTime(now.year, now.month, now.day - i)];
    return ListView(padding: const EdgeInsets.all(16), children: [
      goalCard(),
      card(Text('إجمالي التسبيح: ${s.total}', style: const TextStyle(fontSize: 20))),
      for (final d in week)
        ListTile(title: Text('${d.day}/${d.month}'), trailing: Text('${s.days[dayKey(d)] ?? 0}', style: const TextStyle(fontSize: 18))),
    ]);
  }

  Widget account(BuildContext context) {
    final s = widget.s;
    return ListView(padding: const EdgeInsets.all(16), children: [
      TextFormField(initialValue: s.name, onChanged: (v) => s.update(() => s.name = v),
          decoration: const InputDecoration(labelText: 'اسمك', border: OutlineInputBorder())),
      SwitchListTile(title: const Text('الاهتزاز'), value: s.haptic, onChanged: (v) => s.update(() => s.haptic = v)),
      SwitchListTile(title: const Text('صوت النقر'), value: s.sound, onChanged: (v) => s.update(() => s.sound = v)),
      SwitchListTile(title: const Text('الوضع الليلي'), value: s.dark, onChanged: (v) => s.update(() => s.dark = v)),
      card(const Text('دعم التطبيق وتواصل معنا\n01014059030\nاضغط لنسخ الرقم', textAlign: TextAlign.center),
          onTap: () => Clipboard.setData(const ClipboardData(text: '01014059030'))),
    ]);
  }
}

class Wood extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final circle = Path()..addOval(Offset.zero & size);
    canvas.drawShadow(circle, Colors.black, 12, false);
    canvas.drawPath(circle, Paint()..shader = const RadialGradient(center: Alignment(-0.3, -0.4),
        colors: [Color(0xFF8B5A38), Color(0xFF3E2414)]).createShader(Offset.zero & size));
    canvas.save();
    canvas.clipPath(circle);
    final rnd = Random(5);
    for (var i = 0; i < 40; i++) {
      final y = rnd.nextDouble() * size.height, ph = rnd.nextDouble() * 6;
      final grain = Path()..moveTo(0, y);
      for (var x = 0.0; x <= size.width + 12; x += 12) {
        grain.lineTo(x, y + sin(x / 60 + ph) * 7);
      }
      canvas.drawPath(grain, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = const Color(0xFF2A160A).withAlpha(60));
    }
    canvas.restore();
    final ring = Paint()..style = PaintingStyle.stroke..color = gold..strokeWidth = 3;
    canvas.drawCircle(c, r - 8, ring);
    canvas.drawCircle(c, r - 16, ring..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(Wood oldDelegate) => false;
}

class Adhkar extends StatefulWidget {
  const Adhkar(this.s, this.title, {super.key});
  final Store s;
  final String title;
  @override
  State<Adhkar> createState() => _AdhkarState();
}

class _AdhkarState extends State<Adhkar> {
  late final List<int> left = [for (final d in adhkar[widget.title]!) d.$2];
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          for (final (i, d) in adhkar[widget.title]!.indexed)
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                title: Text(d.$1, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, height: 1.8)),
                subtitle: Text(left[i] == 0 ? 'تم' : 'المتبقي: ${left[i]}', textAlign: TextAlign.center),
                onTap: left[i] == 0
                    ? null
                    : () {
                        setState(() => left[i]--);
                        widget.s.feedback(left[i] == 0);
                      },
              ),
            ),
        ]),
      );
}
