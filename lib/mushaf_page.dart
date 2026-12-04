import 'dart:async';
import 'package:flutter/material.dart';
import 'audio_ui.dart';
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

  @override
  void initState() {
    super.initState();
    cur = widget.page.clamp(1, 604);
    pc = PageController(initialPage: cur - 1);
    _load();
    widget.s.set(() => widget.s.lastPage = cur);
    _arm();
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
    timer?.cancel();
    pc.dispose();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    final ss = surahs;
    final pg = pages;
    final entries = pg == null ? <(int, int)>[] : pg[cur];
    final first = entries.isEmpty ? null : entries.first;
    final sr = (ss != null && first != null) ? ss[first.$1] : null;
    final juz = (sr != null && first != null) ? sr.ayahs[first.$2].juz : 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(sr == null ? 'المصحف' : '${sr.name} • الجزء ${ar(juz)}',
            style: const TextStyle(fontSize: 16)),
        centerTitle: true,
        actions: [
          IconButton(tooltip: 'اذهب إلى صفحة', icon: const Icon(Icons.find_in_page_outlined), onPressed: _jump),
          IconButton(
            tooltip: 'تفسير',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: sr == null
                ? null
                : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => TafsirPage(widget.s, sr, first!.$2))),
          ),
          IconButton(
            tooltip: 'القرّاء',
            icon: const Icon(Icons.record_voice_over_outlined),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => ReciterPage(widget.s))),
          ),
          IconButton(
            tooltip: 'تسميع الصفحة',
            icon: const Icon(Icons.mic_none),
            onPressed: sr == null
                ? null
                : () {
                    qplayer.stop();
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => TasmeePage(widget.s, sr, first!.$2, opt: 4)));
                  },
          ),
        ],
      ),
      body: (ss == null || pg == null)
          ? const Center(child: CircularProgressIndicator())
          : PageView.builder(
              controller: pc,
              itemCount: 604,
              onPageChanged: _changed,
              itemBuilder: (_, i) => MushafPageView(ss, pg[i + 1], i + 1),
            ),
      bottomNavigationBar: sr == null ? null : PlayerBar(widget.s, sr),
    );
  }
}

class _Blk {
  final int kind; // 0 اسم السورة، 1 البسملة، 2 آيات
  final String text;
  final List<(String, int)> ayat;
  _Blk(this.kind, this.text, [List<(String, int)>? a]) : ayat = a ?? [];
}

const _bsm = 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ';

List<_Blk> _blocks(List<Surah> ss, List<(int, int)> entries) {
  final out = <_Blk>[];
  for (final (si, ai) in entries) {
    final sr = ss[si];
    if (ai == 0) {
      out.add(_Blk(0, sr.name));
      if (sr.n != 1 && sr.n != 9) out.add(_Blk(1, _bsm));
    }
    final item = (sr.ayahs[ai].text, ai + 1);
    if (out.isNotEmpty && out.last.kind == 2) {
      out.last.ayat.add(item);
    } else {
      out.add(_Blk(2, '', [item]));
    }
  }
  return out;
}

InlineSpan _span(_Blk b, double fs, Color text, Color accent) {
  return TextSpan(
    style: TextStyle(fontFamily: quranFont, fontSize: fs, height: 1.9, color: text),
    children: [
      for (final (t, n) in b.ayat) ...[
        TextSpan(text: '$t '),
        TextSpan(text: '﴿${ar(n)}﴾ ', style: TextStyle(color: accent)),
      ],
    ],
  );
}

TextStyle _plain(double fs, {bool bold = false, Color? c}) =>
    TextStyle(fontFamily: quranFont, fontSize: fs, height: 1.7, fontWeight: bold ? FontWeight.bold : null, color: c);

double _measure(List<_Blk> bl, double fs, double w) {
  var h = 0.0;
  for (final b in bl) {
    final tp = TextPainter(
      textDirection: TextDirection.rtl,
      textAlign: b.kind == 2 ? TextAlign.justify : TextAlign.center,
      text: b.kind == 2
          ? _span(b, fs, Colors.black, Colors.black)
          : TextSpan(text: b.text, style: _plain(b.kind == 0 ? fs * 1.15 : fs)),
    )..layout(maxWidth: w);
    h += tp.height + (b.kind == 0 ? 20 : b.kind == 1 ? 4 : 0);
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

class MushafPageView extends StatelessWidget {
  final List<Surah> ss;
  final List<(int, int)> entries;
  final int page;
  const MushafPageView(this.ss, this.entries, this.page, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bl = _blocks(ss, entries);
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border.all(color: cs.primary.withAlpha(120), width: 1.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth;
          final h = c.maxHeight - 26;
          final fs = bl.isEmpty ? 20.0 : _fit(bl, page, w, h);
          return Column(
            children: [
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
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                decoration: BoxDecoration(
                                  color: cs.primaryContainer.withAlpha(100),
                                  border: Border.symmetric(
                                      horizontal: BorderSide(color: cs.primary, width: 1.5)),
                                ),
                                child: Text(b.text,
                                    textAlign: TextAlign.center,
                                    style: _plain(fs * 1.15, bold: true, c: cs.onSurface)),
                              )
                            else if (b.kind == 1)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(b.text,
                                    textAlign: TextAlign.center,
                                    style: _plain(fs, c: cs.onSurface)),
                              )
                            else
                              Text.rich(
                                _span(b, fs, cs.onSurface, cs.primary),
                                textAlign: TextAlign.justify,
                              ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 26,
                child: Center(
                  child: Text(ar(page),
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.bold, color: cs.primary)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
