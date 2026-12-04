import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'quran.dart';
import 'store.dart';

enum Phase { idle, listening, graded }

class TasmeePage extends StatefulWidget {
  final Store s;
  final Surah surah;
  final int start;
  const TasmeePage(this.s, this.surah, this.start, {super.key});
  @override
  State<TasmeePage> createState() => _TasmeePageState();
}

class _TasmeePageState extends State<TasmeePage> {
  final SpeechToText stt = SpeechToText();
  bool ready = false;
  bool graded = false;
  String? localeId;
  Phase phase = Phase.idle;
  int idx = 0;
  String heard = '';
  double score = 0;
  String? error;
  final Map<int, double> best = {};

  Ayah get ayah => widget.surah.ayahs[idx];

  @override
  void initState() {
    super.initState();
    idx = widget.start.clamp(0, widget.surah.ayahs.length - 1);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    stt.cancel();
    super.dispose();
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
          if (mounted && phase == Phase.listening) _finish();
        },
        onStatus: (st) {
          if (mounted && (st == 'done' || st == 'notListening') && phase == Phase.listening) {
            Future.delayed(const Duration(milliseconds: 500), _finish);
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

  Future<void> _start() async {
    if (!await _init()) {
      if (mounted) setState(() {});
      return;
    }
    if (!mounted) return;
    setState(() {
      error = null;
      phase = Phase.listening;
      graded = false;
      heard = '';
    });
    try {
      await stt.listen(
        onResult: (r) {
          if (!mounted) return;
          setState(() => heard = r.recognizedWords);
          if (r.finalResult) _finish();
        },
        localeId: localeId,
        listenFor: const Duration(seconds: 120),
        pauseFor: const Duration(seconds: 7),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          listenMode: ListenMode.dictation,
          cancelOnError: true,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          phase = Phase.idle;
          error = 'تعذّر بدء الاستماع';
        });
      }
    }
  }

  void _finish() {
    if (!mounted || phase != Phase.listening || graded) return;
    graded = true;
    stt.stop();
    final sc = matchScore(ayah.text, heard);
    final g = gradeOf(sc);
    if (widget.s.haptic) {
      g == 'ممتاز' ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
    }
    setState(() {
      score = sc;
      phase = Phase.graded;
      if (sc > (best[idx] ?? 0)) best[idx] = sc;
    });
  }

  Future<void> _stopTap() async {
    await stt.stop();
    Future.delayed(const Duration(milliseconds: 800), _finish);
  }

  void _next() {
    if (idx >= widget.surah.ayahs.length - 1) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      idx++;
      phase = Phase.idle;
      heard = '';
    });
    _start();
  }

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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = widget.surah.ayahs.length;
    final listening = phase == Phase.listening;
    final isGraded = phase == Phase.graded;
    final g = isGraded ? gradeOf(score) : '';
    final words = ayah.text.split(' ').where((w) => w.isNotEmpty).toList();
    final last = idx >= total - 1;
    return Scaffold(
      appBar: AppBar(title: Text('تسميع • ${widget.surah.name}', style: const TextStyle(fontSize: 17)), centerTitle: true),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Text('الآية ${ar(idx + 1)} من ${ar(total)}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Text('أُنجز: ${ar(best.values.where((v) => v >= 0.55).length)}',
                      style: TextStyle(color: cs.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                  value: (idx + 1) / total, minHeight: 6, borderRadius: BorderRadius.circular(6)),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withAlpha(170),
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Column(
                      children: [
                        if (isGraded) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
                            decoration: BoxDecoration(
                                color: _gc(g), borderRadius: BorderRadius.circular(30)),
                            child: Text(g,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(height: 8),
                          Text('نسبة التطابق ${ar((score * 100).round())}٪',
                              style: TextStyle(color: cs.onSurfaceVariant)),
                          const SizedBox(height: 16),
                          Text(ayah.text,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontFamily: 'AmiriQuran',
                                  fontSize: 26 * widget.s.textScale,
                                  height: 2.0)),
                        ] else ...[
                          Icon(Icons.visibility_off_outlined, size: 40, color: cs.primary),
                          const SizedBox(height: 10),
                          const Text('الآية مخفية، اقرأها من حفظك',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 6,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              for (final w in words)
                                Container(
                                  height: 14,
                                  width: (norm(w).length * 8 + 10).toDouble(),
                                  decoration: BoxDecoration(
                                    color: cs.outlineVariant,
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (heard.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Divider(color: cs.outlineVariant),
                          const SizedBox(height: 8),
                          Text('سمعتُ: $heard',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant)),
                        ] else if (isGraded) ...[
                          const SizedBox(height: 12),
                          Text('لم أسمع شيئًا',
                              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                        ],
                        if (error != null) ...[
                          const SizedBox(height: 12),
                          Text(error!, textAlign: TextAlign.center, style: TextStyle(color: cs.error)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (isGraded)
                Row(
                  children: [
                    Expanded(
                      child: g == 'إعادة'
                          ? FilledButton.icon(
                              onPressed: _start,
                              icon: const Icon(Icons.replay),
                              label: const Text('إعادة المحاولة'))
                          : OutlinedButton.icon(
                              onPressed: _start,
                              icon: const Icon(Icons.replay),
                              label: const Text('إعادة المحاولة')),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: g == 'إعادة'
                          ? OutlinedButton.icon(
                              onPressed: _next,
                              icon: const Icon(Icons.skip_previous),
                              label: Text(last ? 'إنهاء' : 'التالي'))
                          : FilledButton.icon(
                              onPressed: _next,
                              icon: const Icon(Icons.skip_previous),
                              label: Text(last ? 'إنهاء' : 'التالي')),
                    ),
                  ],
                )
              else ...[
                FloatingActionButton.large(
                  onPressed: listening ? _stopTap : _start,
                  backgroundColor: listening ? cs.error : cs.primary,
                  foregroundColor: listening ? cs.onError : cs.onPrimary,
                  child: Icon(listening ? Icons.stop : Icons.mic, size: 40),
                ),
                const SizedBox(height: 8),
                Text(listening ? 'جارٍ الاستماع… اضغط عند الانتهاء' : 'اضغط لبدء التسميع',
                    style: TextStyle(color: cs.onSurfaceVariant)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
