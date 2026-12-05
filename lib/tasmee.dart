import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'audio_ui.dart';
import 'home.dart' show askText;
import 'quran.dart';
import 'reciters.dart';
import 'store.dart';

// ====================== محرّك المطابقة ======================

enum WS { pending, correct, approx, wrong, missed }

class TWord {
  String text;
  final int ayah;
  final String key, skel;
  WS st = WS.pending;
  String? said;
  bool hinted = false;
  TWord(this.text, this.ayah, this.key, this.skel);
}

String skelOf(String k) {
  final t = k.replaceAll(RegExp('[اويى]'), '');
  return t.isEmpty ? k : t;
}

List<TWord> buildWords(Surah s, int from, int to) {
  final out = <TWord>[];
  for (var a = from; a <= to; a++) {
    for (final w in s.ayahs[a].text.split(' ')) {
      if (w.isEmpty) continue;
      final k = norm(w);
      if (k.isEmpty) {
        if (out.isNotEmpty && out.last.ayah == a) out.last.text = '${out.last.text} $w';
        continue;
      }
      out.add(TWord(w, a, k, skelOf(k)));
    }
  }
  return out;
}

double wordSim(TWord e, String h) => max(strSim(e.key, h), strSim(e.skel, skelOf(h)));

class AlignRes {
  final List<WS> st;
  final List<String?> said;
  final int end;
  AlignRes(this.st, this.said, this.end);
}

/// يحاذي الكلمات المسموعة مع الكلمات المتوقعة بدءًا من base (النهاية حرّة)
AlignRes alignWords(List<TWord> e, int base, List<String> h, double okCut, double apCut) {
  final n = h.length;
  final m = min(e.length - base, n + 40);
  if (n == 0 || m <= 0) return AlignRes(const [], const [], 0);
  const ins = 0.9, del = 1.0, poor = 1.2;
  final cost = List.generate(n + 1, (_) => List<double>.filled(m + 1, 1e9));
  final bp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  cost[0][0] = 0;
  for (var i = 0; i <= n; i++) {
    for (var j = 0; j <= m; j++) {
      if (i == 0 && j == 0) continue;
      var best = 1e9;
      var b = 0;
      if (i > 0 && j > 0) {
        final sm = wordSim(e[base + j - 1], h[i - 1]);
        final c = cost[i - 1][j - 1] + (sm >= apCut ? 1 - sm : poor);
        if (c < best) {
          best = c;
          b = 0;
        }
      }
      if (i > 1 && j > 0) {
        final sm = wordSim(e[base + j - 1], h[i - 2] + h[i - 1]);
        if (sm >= okCut) {
          final c = cost[i - 2][j - 1] + (1 - sm);
          if (c < best) {
            best = c;
            b = 3;
          }
        }
      }
      if (i > 0) {
        final c = cost[i - 1][j] + ins;
        if (c < best) {
          best = c;
          b = 1;
        }
      }
      if (j > 0) {
        final c = cost[i][j - 1] + del;
        if (c < best) {
          best = c;
          b = 2;
        }
      }
      cost[i][j] = best;
      bp[i][j] = b;
    }
  }
  var bj = 0;
  var bc = 1e9;
  for (var j = 0; j <= m; j++) {
    if (cost[n][j] <= bc + 1e-9) {
      if (cost[n][j] < bc) bc = cost[n][j];
      bj = j;
    }
  }
  final st = List<WS>.filled(bj, WS.missed);
  final said = List<String?>.filled(bj, null);
  var i = n, j = bj;
  WS grade(double sm) => sm >= okCut ? WS.correct : (sm >= apCut ? WS.approx : WS.wrong);
  while (i > 0 || j > 0) {
    final b = bp[i][j];
    if (b == 0) {
      st[j - 1] = grade(wordSim(e[base + j - 1], h[i - 1]));
      said[j - 1] = h[i - 1];
      i--;
      j--;
    } else if (b == 3) {
      st[j - 1] = grade(wordSim(e[base + j - 1], h[i - 2] + h[i - 1]));
      said[j - 1] = '${h[i - 2]} ${h[i - 1]}';
      i -= 2;
      j--;
    } else if (b == 1) {
      i--;
    } else {
      st[j - 1] = WS.missed;
      j--;
    }
  }
  return AlignRes(st, said, bj);
}

// ====================== الشاشة ======================

const _optLabels = ['آية', '٣ آيات', '٥ آيات', '١٠ آيات', 'الصفحة', 'للنهاية'];
const _optCounts = [1, 3, 5, 10, 0, 0];

class TasmeePage extends StatefulWidget {
  final Store s;
  final Surah surah;
  final int start;
  final int opt;
  const TasmeePage(this.s, this.surah, this.start, {this.opt = 1, super.key});
  @override
  State<TasmeePage> createState() => _TasmeePageState();
}

class _TasmeePageState extends State<TasmeePage> {
  final SpeechToText stt = SpeechToText();
  final ScrollController sc = ScrollController();
  bool ready = false, active = false, sessionOn = false, revealAll = false;
  String? localeId, error, hintText;
  int from = 0, to = 0, opt = 1, cursor = 0, base = 0, sid = 0, fails = 0, lead = 0;
  double level = 0;
  String heard = '';
  List<String> alts = [];
  Timer? hintTimer;
  late List<TWord> words;
  final Map<int, List<TWord>> byAyah = {};
  final Map<int, GlobalKey> keys = {};
  final Set<int> fb = {};

  double get okCut => const [0.72, 0.8, 0.9][widget.s.strict];
  double get apCut => const [0.5, 0.6, 0.7][widget.s.strict];

  @override
  void initState() {
    super.initState();
    opt = widget.opt;
    from = widget.start.clamp(0, widget.surah.ayahs.length - 1);
    _build();
  }

  @override
  void dispose() {
    active = false;
    stt.cancel();
    aplayer.stop();
    hintTimer?.cancel();
    sc.dispose();
    super.dispose();
  }

  void _build() {
    final ays = widget.surah.ayahs;
    from = from.clamp(0, ays.length - 1);
    if (opt == 4) {
      var t = from;
      while (t + 1 < ays.length && ays[t + 1].page == ays[from].page) {
        t++;
      }
      to = t;
    } else if (opt == 5) {
      to = ays.length - 1;
    } else {
      to = min(from + _optCounts[opt] - 1, ays.length - 1);
    }
    words = buildWords(widget.surah, from, to);
    byAyah.clear();
    keys.clear();
    fb.clear();
    for (var a = from; a <= to; a++) {
      byAyah[a] = [];
      keys[a] = GlobalKey();
    }
    for (final w in words) {
      byAyah[w.ayah]!.add(w);
    }
    cursor = 0;
    base = 0;
    lead = 0;
    heard = '';
    alts = [];
    revealAll = false;
    error = null;
  }

  Future<void> _stopAll() async {
    active = false;
    sessionOn = false;
    sid++;
    try {
      await stt.cancel();
    } catch (_) {}
  }

  String? _pick(List<LocaleName> l) {
    String n(String x) => x.replaceAll('-', '_');
    for (final pref in ['ar_EG', 'ar_SA']) {
      for (final x in l) {
        if (n(x.localeId) == pref) return x.localeId;
      }
    }
    for (final x in l) {
      if (n(x.localeId).startsWith('ar')) return x.localeId;
    }
    return null;
  }

  Future<bool> _init() async {
    if (ready) return true;
    try {
      ready = await stt.initialize(
        onError: (e) {
          if (mounted && sessionOn) {
            final id = sid;
            Future.delayed(const Duration(milliseconds: 300), () {
              if (id == sid) _endSession();
            });
          }
        },
        onStatus: (st) {
          if (mounted && sessionOn && (st == 'done' || st == 'notListening')) {
            final id = sid;
            Future.delayed(const Duration(milliseconds: 500), () {
              if (id == sid) _endSession();
            });
          }
        },
      );
      if (ready) {
        localeId = _pick(await stt.locales());
        if (localeId == null) {
          ready = false;
          error = 'لم أجد لغة عربية للتعرّف على الصوت، ثبّت حزمة اللغة العربية من إعدادات خدمات Google.';
        }
      } else {
        error = 'التعرّف على الصوت غير متاح، تأكد من السماح للتطبيق باستخدام الميكروفون.';
      }
    } catch (_) {
      ready = false;
      error = 'التعرّف على الصوت غير متاح على هذا الجهاز.';
    }
    return ready;
  }

  List<String> _toks(String s) => norm(s).split(' ').where((w) => w.isNotEmpty).toList();

  void _apply(AlignRes a, int b) {
    for (var k = b; k < words.length; k++) {
      words[k].st = WS.pending;
      words[k].said = null;
    }
    for (var k = 0; k < a.end; k++) {
      words[b + k].st = a.st[k];
      words[b + k].said = a.said[k];
    }
    // بدء تلقائي: إن بدأ القارئ من منتصف المقطع لا نحاسبه على ما قبله
    if (b == 0) {
      var k = 0;
      while (k < a.end && a.st[k] == WS.missed) {
        k++;
      }
      if (k >= 3 && k < a.end) {
        for (var i = 0; i < k; i++) {
          words[i].st = WS.pending;
          words[i].said = null;
        }
        lead = k;
      } else {
        lead = 0;
      }
    }
  }

  /// يختار أفضل مطابقة بين النص الأول والبدائل التي يقدّمها المتعرّف على الصوت
  AlignRes _bestAlign(int b) {
    final cands = <String>{heard, ...alts}.where((x) => x.trim().isNotEmpty).toList();
    AlignRes? best;
    var bq = -1e9;
    for (final c in cands) {
      final a = alignWords(words, b, _toks(c), okCut, apCut);
      var q = 0.0;
      for (final s in a.st) {
        q += switch (s) {
          WS.correct => 1.0,
          WS.approx => 0.7,
          WS.wrong => -0.2,
          _ => -0.5,
        };
      }
      if (q > bq || (q == bq && best != null && a.end > best.end)) {
        best = a;
        bq = q;
      }
    }
    return best ?? AlignRes(const [], const [], 0);
  }

  int get focusIndex {
    final k = words.indexWhere((w) => w.st == WS.pending, min(lead, words.length));
    return k < 0 ? words.length - 1 : k;
  }

  void _scroll() {
    if (words.isEmpty) return;
    final a = words[focusIndex].ayah;
    final ctx = keys[a]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          duration: const Duration(milliseconds: 300), alignment: 0.15);
    }
  }

  void _preview() {
    _apply(_bestAlign(base), base);
    if (mounted) setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _scroll());
  }

  Future<void> _session() async {
    if (!await _init()) {
      active = false;
      if (mounted) setState(() {});
      return;
    }
    if (!mounted || !active) return;
    await aplayer.stop();
    sid++;
    sessionOn = true;
    base = cursor;
    heard = '';
    alts = [];
    setState(() => error = null);
    try {
      await stt.listen(
        onResult: (r) {
          if (!mounted || !sessionOn) return;
          heard = r.recognizedWords;
          alts = r.alternates.map((x) => x.recognizedWords).toList();
          _preview();
          if (r.finalResult) _endSession();
        },
        onSoundLevelChange: (l) {
          if (mounted && (l - level).abs() > 0.8) setState(() => level = l);
        },
        localeId: localeId,
        listenFor: const Duration(minutes: 2),
        pauseFor: const Duration(seconds: 8),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          listenMode: ListenMode.dictation,
          cancelOnError: false,
        ),
      );
    } catch (_) {
      sessionOn = false;
      active = false;
      if (mounted) setState(() => error = 'تعذّر بدء الاستماع');
    }
  }

  void _endSession() {
    if (!sessionOn) return;
    sessionOn = false;
    if (heard.trim().isNotEmpty) {
      final a = _bestAlign(base);
      _apply(a, base);
      if (a.end > 0) {
        cursor = base + a.end;
        fails = 0;
      } else {
        fails++;
      }
    } else {
      fails++;
    }
    level = 0;
    _feedback();
    if (!mounted) return;
    setState(() {});
    if (!active) return;
    if (cursor >= words.length) {
      _complete();
      return;
    }
    if (fails >= 5) {
      active = false;
      setState(() => error = 'لم أسمع شيئًا، تأكد من الميكروفون والاتصال ثم أعد المحاولة');
      return;
    }
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted && active && !sessionOn) _session();
    });
  }

  /// صوت واهتزاز عند اكتمال كل آية (مرة واحدة)
  void _feedback() {
    for (var a = from; a <= to; a++) {
      if (fb.contains(a) || !_done(a) || (byAyah[a] ?? []).every((w) => w.st == WS.pending)) {
        continue;
      }
      // لا نكافئ آية تخطّاها البدء التلقائي
      if (byAyah[a]!.first.st == WS.pending) continue;
      fb.add(a);
      final g = gradeOf(_score(a));
      final s = widget.s;
      if (s.soundOn && (g == 'ممتاز' || g == 'جيد جدًا')) s.sfx.complete(s.volume);
      if (s.haptic) {
        g == 'ممتاز' ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
      }
    }
  }

  Future<void> _toggle() async {
    if (active) {
      active = false;
      try {
        await stt.stop();
      } catch (_) {}
      Future.delayed(const Duration(milliseconds: 700), () {
        _endSession();
        if (mounted) {
          setState(() {});
          _summary();
        }
      });
    } else {
      revealAll = false;
      fails = 0;
      active = true;
      setState(() {});
      _session();
    }
  }

  void _complete() {
    active = false;
    try {
      stt.stop();
    } catch (_) {}
    if (widget.s.haptic) HapticFeedback.heavyImpact();
    setState(() {});
    _summary();
  }

  void _hint() {
    final k = words.indexWhere((w) => w.st == WS.pending, min(lead, words.length));
    if (k < 0) return;
    words[k].hinted = true;
    hintText = words[k].text;
    hintTimer?.cancel();
    hintTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => hintText = null);
    });
    setState(() {});
  }

  Future<void> _listenFirst() async {
    if (active) await _toggle();
    final a = words.isEmpty ? from : words[focusIndex].ayah;
    await startAyahAudio(widget.s, widget.surah, a, a + 1);
  }

  Future<void> _restartFrom(int ayah) async {
    await _stopAll();
    final k = words.indexWhere((w) => w.ayah == ayah);
    if (k < 0) return;
    for (var i = k; i < words.length; i++) {
      words[i].st = WS.pending;
      words[i].said = null;
      words[i].hinted = false;
    }
    fb.removeWhere((a) => a >= ayah);
    cursor = k;
    base = k;
    lead = min(lead, k);
    heard = '';
    error = null;
    if (mounted) setState(() {});
  }

  Future<void> _reset({int? newFrom, int? newOpt}) async {
    await _stopAll();
    if (newFrom != null) from = newFrom;
    if (newOpt != null) opt = newOpt;
    _build();
    if (mounted) setState(() {});
  }

  double _score(int a) {
    final ws = byAyah[a] ?? [];
    if (ws.isEmpty) return 0;
    var s = 0.0;
    for (final w in ws) {
      s += switch (w.st) {
        WS.correct => w.hinted ? 0.6 : 1.0,
        WS.approx => w.hinted ? 0.5 : 0.75,
        _ => 0.0,
      };
    }
    return s / ws.length;
  }

  bool _done(int a) => (byAyah[a] ?? []).every((w) => w.st != WS.pending);

  Color _gc(String g) {
    switch (g) {
      case 'ممتاز':
        return Colors.green.shade600;
      case 'جيد جدًا':
        return Colors.blue.shade600;
      case 'جيد':
        return Colors.orange.shade700;
      default:
        return Colors.red.shade600;
    }
  }

  int get _mistakes => words.where((w) => w.st == WS.wrong || w.st == WS.missed).length;

  /// تفاصيل آية: الكلمات الخاطئة وما سُمع بدلًا منها
  void _details(int a) {
    final ws = (byAyah[a] ?? []).where((w) => w.st == WS.wrong || w.st == WS.missed).toList();
    final g = gradeOf(_score(a));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
                decoration:
                    BoxDecoration(color: _gc(g), borderRadius: BorderRadius.circular(20)),
                child: Text('${widget.surah.name} • آية ${ar(a + 1)} • $g',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 12),
              if (ws.isEmpty)
                const Text('لا أخطاء في هذه الآية، أحسنت!')
              else
                for (final w in ws)
                  ListTile(
                    dense: true,
                    leading: Icon(w.st == WS.missed ? Icons.remove_circle_outline : Icons.close,
                        color: Colors.red.shade600),
                    title: Text(w.text,
                        style: const TextStyle(fontFamily: quranFont, fontSize: 22)),
                    subtitle: Text(w.st == WS.missed
                        ? 'لم تُقرأ'
                        : ((w.said ?? '').isEmpty ? 'قُرئت بشكل مختلف' : 'سُمعت: ${w.said}')),
                  ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        startAyahAudio(widget.s, widget.surah, a, a + 1);
                      },
                      icon: const Icon(Icons.headphones_outlined),
                      label: const Text('استمع للآية'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _restartFrom(a);
                        _toggle();
                      },
                      icon: const Icon(Icons.replay),
                      label: const Text('أعد من هنا'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _summary() {
    final ays = [
      for (var a = from; a <= to; a++)
        if (_done(a) && byAyah[a]!.first.st != WS.pending) a
    ];
    if (ays.isEmpty || !mounted) return;
    final grades = {for (final a in ays) a: gradeOf(_score(a))};
    final cnt = {'ممتاز': 0, 'جيد جدًا': 0, 'جيد': 0, 'إعادة': 0};
    for (final g in grades.values) {
      cnt[g] = cnt[g]! + 1;
    }
    final avg = ays.map(_score).reduce((x, y) => x + y) / ays.length;
    final weak = [
      for (final a in ays)
        if (grades[a] == 'إعادة') a
    ];
    final overall = gradeOf(avg);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
                decoration:
                    BoxDecoration(color: _gc(overall), borderRadius: BorderRadius.circular(30)),
                child: Text(overall,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 8),
              Text(
                  'نسبة الإتقان ${ar((avg * 100).round())}٪ • ${ar(ays.length)} آية • ${ar(_mistakes)} خطأ'),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final g in ['ممتاز', 'جيد جدًا', 'جيد', 'إعادة'])
                    Chip(
                      backgroundColor: _gc(g).withAlpha(40),
                      side: BorderSide(color: _gc(g)),
                      label: Text('$g: ${ar(cnt[g]!)}'),
                    ),
                ],
              ),
              if (weak.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('آيات تحتاج إعادة: ${weak.map((a) => ar(a + 1)).join('، ')}',
                    textAlign: TextAlign.center),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  if (weak.isNotEmpty)
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _restartFrom(weak.first);
                          _toggle();
                        },
                        child: const Text('أعد الآيات الضعيفة'),
                      ),
                    ),
                  if (weak.isNotEmpty) const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _reset();
                      },
                      child: const Text('إعادة الكل'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _word(TWord w, ColorScheme cs) {
    final show = revealAll || w.st != WS.pending;
    final fs = 24 * widget.s.textScale;
    if (!show) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        height: 12,
        width: (w.key.length * 7 + 10).toDouble(),
        decoration: BoxDecoration(
            color: cs.outlineVariant.withAlpha(180), borderRadius: BorderRadius.circular(6)),
      );
    }
    Color c;
    switch (w.st) {
      case WS.correct:
        c = w.hinted ? Colors.orange.shade700 : Colors.green.shade700;
        break;
      case WS.approx:
        c = Colors.orange.shade700;
        break;
      case WS.wrong:
      case WS.missed:
        c = Colors.red.shade600;
        break;
      default:
        c = cs.onSurface;
    }
    final bad = w.st == WS.wrong || w.st == WS.missed;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          w.text,
          style: TextStyle(
            fontFamily: quranFont,
            fontSize: fs,
            height: 1.7,
            color: c,
            decoration: bad ? TextDecoration.underline : TextDecoration.none,
            decorationStyle: TextDecorationStyle.dotted,
            decorationColor: c,
          ),
        ),
        if (w.st == WS.wrong && (w.said ?? '').isNotEmpty)
          Text(w.said!, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
      ],
    );
  }

  Widget _ayahCard(int a, ColorScheme cs) {
    final ws = byAyah[a]!;
    final skipped = ws.first.st == WS.pending && a < (words.isEmpty ? 0 : words[min(lead, words.length - 1)].ayah);
    final done = _done(a) && !skipped;
    final cur = active && words.isNotEmpty && words[focusIndex].ayah == a;
    final g = done ? gradeOf(_score(a)) : '';
    return GestureDetector(
      onLongPress: () => _restartFrom(a),
      onTap: done ? () => _details(a) : null,
      child: Opacity(
        opacity: skipped ? 0.45 : 1,
        child: Container(
          key: keys[a],
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withAlpha(cur ? 230 : 150),
            borderRadius: BorderRadius.circular(20),
            border: cur ? Border.all(color: cs.primary, width: 2) : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    decoration: BoxDecoration(
                        color: cs.primaryContainer, borderRadius: BorderRadius.circular(10)),
                    child: Text('﴿${ar(a + 1)}﴾',
                        style: TextStyle(
                            color: cs.onPrimaryContainer, fontWeight: FontWeight.bold)),
                  ),
                  const Spacer(),
                  if (done)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration:
                          BoxDecoration(color: _gc(g), borderRadius: BorderRadius.circular(16)),
                      child: Text(g,
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [for (final w in ws) _word(w, cs)]),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final doneWords = words.where((w) => w.st != WS.pending).length;
    final ring = 92.0 + (level.clamp(0, 12)) * 3.5;
    return Scaffold(
      appBar: AppBar(
        title: Text('تسميع • ${widget.surah.name}', style: const TextStyle(fontSize: 17)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: revealAll ? 'إخفاء' : 'إظهار الكل',
            icon: Icon(revealAll ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            onPressed: () => setState(() => revealAll = !revealAll),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.flag_outlined, size: 18),
                    label: Text('من الآية ${ar(from + 1)}'),
                    onPressed: () async {
                      final v = await askText(context, 'ابدأ من الآية',
                          'من ١ إلى ${ar(widget.surah.ayahs.length)}',
                          number: true);
                      final n = int.tryParse(v ?? '');
                      if (n != null && n >= 1 && n <= widget.surah.ayahs.length) {
                        _reset(newFrom: n - 1);
                      }
                    },
                  ),
                  for (var i = 0; i < _optLabels.length; i++)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 8),
                      child: ChoiceChip(
                        label: Text(_optLabels[i]),
                        selected: opt == i,
                        onSelected: (_) => _reset(newOpt: i),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
              child: Column(
                children: [
                  LinearProgressIndicator(
                    value: words.isEmpty ? 0 : doneWords / words.length,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                          'الكلمات: ${ar(doneWords)} من ${ar(words.length)} • الأخطاء: ${ar(_mistakes)}',
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                      const Spacer(),
                      Text('اضغط على آية لتفاصيلها • مطولًا للبدء منها',
                          style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: sc,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                itemCount: to - from + 1,
                itemBuilder: (_, i) => _ayahCard(from + i, cs),
              ),
            ),
            ListenableBuilder(
              listenable: aplayer,
              builder: (context, _) => aplayer.active
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                      child: Row(
                        children: [
                          Icon(Icons.graphic_eq, color: cs.primary, size: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text('تُسمَع الآية ${ar(aplayer.ayah + 1)} بصوت ${aplayer.name}',
                                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                          ),
                          IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: aplayer.stop,
                              icon: const Icon(Icons.close, size: 18)),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            if (hintText != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: Colors.amber.withAlpha(60), borderRadius: BorderRadius.circular(14)),
                child: Text('تلميح: $hintText',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: quranFont, fontSize: 22, color: cs.onSurface)),
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Text(error!, textAlign: TextAlign.center, style: TextStyle(color: cs.error)),
              ),
            if (active && heard.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Text('سمعتُ: $heard',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                          onPressed: _listenFirst, icon: const Icon(Icons.headphones_outlined)),
                      const Text('استمع', style: TextStyle(fontSize: 11)),
                    ],
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                          onPressed: _hint, icon: const Icon(Icons.lightbulb_outline)),
                      const Text('تلميح', style: TextStyle(fontSize: 11)),
                    ],
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 120,
                        height: 112,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: active ? ring : 0,
                              height: active ? ring : 0,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: cs.error.withAlpha(45),
                              ),
                            ),
                            FloatingActionButton.large(
                              onPressed: _toggle,
                              backgroundColor: active ? cs.error : cs.primary,
                              foregroundColor: active ? cs.onError : cs.onPrimary,
                              child: Icon(active ? Icons.stop : Icons.mic, size: 38),
                            ),
                          ],
                        ),
                      ),
                      Text(active ? 'جارٍ الاستماع…' : 'ابدأ التسميع',
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    ],
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                          onPressed: () => _reset(), icon: const Icon(Icons.replay)),
                      const Text('من البداية', style: TextStyle(fontSize: 11)),
                    ],
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                          onPressed: () {
                            _summary();
                          },
                          icon: const Icon(Icons.fact_check_outlined)),
                      const Text('النتيجة', style: TextStyle(fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
