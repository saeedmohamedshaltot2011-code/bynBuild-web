import 'dart:async';
import 'dart:math';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'audio_ui.dart';
import 'gen_flags.dart';
import 'home.dart' show askText;
import 'quran.dart';
import 'reciters.dart';
import 'store.dart';
import 'tafsir.dart';
import 'tasmee.dart';

class MushafPager extends StatefulWidget {
  final Store s;
  final int page;
  const MushafPager(this.s, this.page, {super.key});
  @override
  State<MushafPager> createState() => _MushafPagerState();
}

class _MushafPagerState extends State<MushafPager> {
  late final PageController pc;
  late int cur;
  Timer? timer;
  List<Surah>? surahs;
  List<List<(int, int)>>? pages;
  int _lastAudio = -1;

  @override
  void initState() {
    super.initState();
    cur = widget.page.clamp(1, 604);
    pc = PageController(initialPage: cur - 1);
    _load();
    widget.s.set(() => widget.s.lastPage = cur);
    _arm();
    aplayer.addListener(_onAudio);
  }

  Future<void> _load() async {
    final a = await QuranData.load();
    final b = await QuranData.pages();
    if (mounted) {
      setState(() {
        surahs = a;
        pages = b;
      });
    }
  }

  @override
  void dispose() {
    aplayer.removeListener(_onAudio);
    timer?.cancel();
    pc.dispose();
    super.dispose();
  }

  void _onAudio() {
    if (!mounted) return;
    final ss = surahs;
    if (aplayer.active && ss != null && aplayer.surah >= 1 && aplayer.surah <= ss.length) {
      final id = aplayer.surah * 1000 + aplayer.ayah;
      if (id != _lastAudio) {
        _lastAudio = id;
        final pgn = ss[aplayer.surah - 1].ayahs[aplayer.ayah].page;
        if (pgn != cur && pc.hasClients) {
          pc.animateToPage(pgn - 1,
              duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
        }
      }
    }
    setState(() {});
  }

  void _arm() {
    timer?.cancel();
    final p = cur;
    timer = Timer(const Duration(seconds: 6), () => widget.s.markPage(p));
  }

  void _changed(int i) {
    setState(() => cur = i + 1);
    widget.s.set(() => widget.s.lastPage = cur);
    _arm();
  }

  Future<void> _jump() async {
    final v = await askText(context, 'اذهب إلى صفحة', 'من ١ إلى ٦٠٤', number: true);
    final n = int.tryParse(v ?? '');
    if (n != null && n >= 1 && n <= 604) pc.jumpToPage(n - 1);
  }

  void _tafsir(Surah sr, int ai) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => TafsirPage(widget.s, sr, ai)));

  void _tasmee(Surah sr, int ai) {
    qplayer.stop();
    aplayer.stop();
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => TasmeePage(widget.s, sr, ai, opt: 4)));
  }

  void _ayahSheet(int si, int ai) {
    final sr = surahs![si];
    final a = sr.ayahs[ai];
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: Text('${sr.name} • الآية ${ar(ai + 1)}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            ),
            ListTile(
              leading: const Icon(Icons.play_circle_outline),
              title: const Text('استماع من هذه الآية'),
              onTap: () {
                Navigator.pop(ctx);
                startAyahAudio(widget.s, sr, ai, sr.ayahs.length);
              },
            ),
            ListTile(
              leading: const Icon(Icons.repeat_one),
              title: const Text('استماع لهذه الآية فقط'),
              onTap: () {
                Navigator.pop(ctx);
                startAyahAudio(widget.s, sr, ai, ai + 1);
              },
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('تفسير ابن كثير'),
              onTap: () {
                Navigator.pop(ctx);
                _tafsir(sr, ai);
              },
            ),
            ListTile(
              leading: const Icon(Icons.mic_none),
              title: const Text('تسميع من هذه الآية'),
              onTap: () {
                Navigator.pop(ctx);
                _tasmee(sr, ai);
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('نسخ الآية'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: a.text));
                Navigator.pop(ctx);
                snack(context, 'تم نسخ الآية');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ss = surahs;
    final pg = pages;
    final entries = pg == null ? <(int, int)>[] : pg[cur];
    final first = entries.isEmpty ? null : entries.first;
    final sr = (ss != null && first != null) ? ss[first.$1] : null;
    final juz = (sr != null && first != null) ? sr.ayahs[first.$2].juz : 0;
    final hl = aplayer.active ? (aplayer.surah - 1, aplayer.ayah) : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(sr == null ? 'المصحف' : '${sr.name} • الجزء ${ar(juz)}',
            style: const TextStyle(fontSize: 16)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'استماع للصفحة',
            icon: const Icon(Icons.headphones_outlined),
            onPressed: sr == null ? null : () => startAyahAudio(widget.s, sr, first!.$2, sr.ayahs.length),
          ),
          IconButton(
            tooltip: 'تفسير',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: sr == null ? null : () => _tafsir(sr, first!.$2),
          ),
          IconButton(
            tooltip: 'تسميع الصفحة',
            icon: const Icon(Icons.mic_none),
            onPressed: sr == null ? null : () => _tasmee(sr, first!.$2),
          ),
          PopupMenuButton<int>(
            onSelected: (v) {
              if (v == 0) {
                _jump();
              } else {
                Navigator.push(
                    context, MaterialPageRoute(builder: (_) => ReciterPage(widget.s)));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 0, child: Text('اذهب إلى صفحة')),
              PopupMenuItem(value: 1, child: Text('القرّاء')),
            ],
          ),
        ],
      ),
      body: (ss == null || pg == null)
          ? const Center(child: CircularProgressIndicator())
          : PageView.builder(
              controller: pc,
              itemCount: 604,
              onPageChanged: _changed,
              itemBuilder: (_, i) =>
                  MushafPageView(ss, pg[i + 1], i + 1, hl: hl, onTap: _ayahSheet),
            ),
      bottomNavigationBar: sr == null ? null : BottomPlayer(widget.s, sr),
    );
  }
}

class _Blk {
  final int kind; // 0 اسم السورة، 1 البسملة، 2 آيات
  final String text;
  final int si;
  final List<(String, int)> ayat;
  _Blk(this.kind, this.text, {this.si = -1, List<(String, int)>? a}) : ayat = a ?? [];
}

const _bsm = 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ';

List<_Blk> _blocks(List<Surah> ss, List<(int, int)> entries) {
  final out = <_Blk>[];
  for (final (si, ai) in entries) {
    final sr = ss[si];
    if (ai == 0) {
      out.add(_Blk(0, sr.name, si: si));
      if (sr.n != 1 && sr.n != 9) out.add(_Blk(1, _bsm, si: si));
    }
    final item = (sr.ayahs[ai].text, ai + 1);
    if (out.isNotEmpty && out.last.kind == 2) {
      out.last.ayat.add(item);
    } else {
      out.add(_Blk(2, '', si: si, a: [item]));
    }
  }
  return out;
}

InlineSpan _span(_Blk b, double fs, Color text, Color accent,
    {(int, int)? hl, Color? hlColor, TapGestureRecognizer Function(int, int)? rec}) {
  return TextSpan(
    style: TextStyle(fontFamily: quranFont, fontSize: fs, height: 1.9, color: text),
    children: [
      for (final (t, n) in b.ayat) ...[
        TextSpan(
          text: '$t ',
          recognizer: rec?.call(b.si, n - 1),
          style: (hl != null && hl.$1 == b.si && hl.$2 == n - 1)
              ? TextStyle(backgroundColor: hlColor)
              : null,
        ),
        TextSpan(
          text: hasQuranFont ? '\u06DD${ar(n)} ' : '﴿${ar(n)}﴾ ',
          recognizer: rec?.call(b.si, n - 1),
          style: TextStyle(
            color: accent,
            fontWeight: FontWeight.bold,
            backgroundColor: (hl != null && hl.$1 == b.si && hl.$2 == n - 1) ? hlColor : null,
          ),
        ),
      ],
    ],
  );
}

TextStyle _plain(double fs, {bool bold = false, Color? c}) => TextStyle(
    fontFamily: quranFont,
    fontSize: fs,
    height: 1.7,
    fontWeight: bold ? FontWeight.bold : null,
    color: c);

double _measure(List<_Blk> bl, double fs, double w) {
  var h = 0.0;
  for (final b in bl) {
    final tp = TextPainter(
      textDirection: TextDirection.rtl,
      textAlign: b.kind == 2 ? TextAlign.justify : TextAlign.center,
      text: b.kind == 2
          ? _span(b, fs, Colors.black, Colors.black)
          : TextSpan(text: b.text, style: _plain(b.kind == 0 ? fs * 1.1 : fs)),
    )..layout(maxWidth: b.kind == 0 ? w - 44 : w);
    h += tp.height + (b.kind == 0 ? 26 : b.kind == 1 ? 4 : 0);
    tp.dispose();
  }
  return h;
}

final Map<String, double> _fitCache = {};

double _fit(List<_Blk> bl, int page, double w, double h) {
  final key = '$page-${w.round()}-${h.round()}';
  final c = _fitCache[key];
  if (c != null) return c;
  var lo = 10.0, hi = 40.0;
  for (var k = 0; k < 9; k++) {
    final mid = (lo + hi) / 2;
    if (_measure(bl, mid, w) <= h) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  _fitCache[key] = lo;
  return lo;
}

Widget _diamond(Color c) =>
    Transform.rotate(angle: pi / 4, child: Container(width: 9, height: 9, color: c));

class MushafPageView extends StatefulWidget {
  final List<Surah> ss;
  final List<(int, int)> entries;
  final int page;
  final (int, int)? hl;
  final void Function(int si, int ai) onTap;
  const MushafPageView(this.ss, this.entries, this.page,
      {this.hl, required this.onTap, super.key});
  @override
  State<MushafPageView> createState() => _MushafPageViewState();
}

class _MushafPageViewState extends State<MushafPageView> {
  final Map<int, TapGestureRecognizer> _rec = {};

  TapGestureRecognizer _r(int si, int ai) => _rec.putIfAbsent(
      si * 1000 + ai, () => TapGestureRecognizer()..onTap = () => widget.onTap(si, ai));

  @override
  void dispose() {
    for (final r in _rec.values) {
      r.dispose();
    }
    super.dispose();
  }

  Widget _banner(String name, double fs, ColorScheme cs) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        border: Border.all(color: cs.tertiary, width: 1.4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [
            cs.tertiary.withAlpha(70),
            cs.tertiary.withAlpha(20),
            cs.tertiary.withAlpha(70),
          ]),
          border: Border.all(color: cs.tertiary.withAlpha(150), width: 0.8),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          children: [
            _diamond(cs.tertiary),
            Expanded(
              child: Text(name,
                  textAlign: TextAlign.center,
                  style: _plain(fs * 1.1, bold: true, c: cs.onSurface)),
            ),
            _diamond(cs.tertiary),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bl = _blocks(widget.ss, widget.entries);
    final first = widget.entries.isEmpty ? null : widget.entries.first;
    final sr = first == null ? null : widget.ss[first.$1];
    final juz = (sr == null || first == null) ? 0 : sr.ayahs[first.$2].juz;
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: dark ? cs.surfaceContainer : const Color(0xFFFFFDF6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.tertiary, width: 2),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(30), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: cs.primary.withAlpha(110), width: 1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            final h = c.maxHeight - 24 - 34;
            final fs = bl.isEmpty ? 20.0 : _fit(bl, widget.page, w, h);
            return Column(
              children: [
                SizedBox(
                  height: 24,
                  child: Row(
                    children: [
                      Text(sr?.name ?? '',
                          style: TextStyle(fontSize: 12, color: cs.tertiary, fontWeight: FontWeight.bold)),
                      const Spacer(),
                      Text('الجزء ${ar(juz)}',
                          style: TextStyle(fontSize: 12, color: cs.tertiary, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                SizedBox(
                  height: h,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: w,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final b in bl)
                              if (b.kind == 0)
                                _banner(b.text, fs, cs)
                              else if (b.kind == 1)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(b.text,
                                      textAlign: TextAlign.center,
                                      style: _plain(fs, c: cs.onSurface)),
                                )
                              else
                                Text.rich(
                                  _span(b, fs, cs.onSurface, cs.tertiary,
                                      hl: widget.hl,
                                      hlColor: cs.primary.withAlpha(50),
                                      rec: _r),
                                  textAlign: TextAlign.justify,
                                ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 34,
                  child: Row(
                    children: [
                      Expanded(child: Container(height: 1, color: cs.tertiary.withAlpha(110))),
                      const SizedBox(width: 8),
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: cs.tertiary, width: 1.5),
                        ),
                        child: Text(ar(widget.page),
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold, color: cs.onSurface)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Container(height: 1, color: cs.tertiary.withAlpha(110))),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
