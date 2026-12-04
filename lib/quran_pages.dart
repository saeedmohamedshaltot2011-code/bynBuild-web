import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'quran.dart';
import 'reciters.dart';
import 'store.dart';
import 'tasmee.dart';

const quranFont = 'AmiriQuran';

String _fmt(Duration d) {
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  if (d.inHours > 0) return '${d.inHours}:${(d.inMinutes % 60).toString().padLeft(2, '0')}:$s';
  return '${d.inMinutes}:$s';
}

class QuranPage extends StatefulWidget {
  final Store s;
  const QuranPage(this.s, {super.key});
  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  final Future<List<Surah>> f = QuranData.load();
  String q = '';

  void _open(Surah sr) {
    widget.s.set(() => widget.s.lastSurah = sr.n);
    Navigator.push(context, MaterialPageRoute(builder: (_) => QuranReader(widget.s, sr)));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('المصحف الشريف'), centerTitle: true),
      body: FutureBuilder<List<Surah>>(
        future: f,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('تعذّر تحميل المصحف'));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final all = snap.data!;
          final nq = norm(q);
          final list = all
              .where((x) => q.trim().isEmpty || norm(x.name).contains(nq) || '${x.n}' == q.trim())
              .toList();
          final last = widget.s.lastSurah;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  onChanged: (v) => setState(() => q = v),
                  decoration: InputDecoration(
                    hintText: 'ابحث باسم السورة أو رقمها',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: cs.surfaceContainerHighest.withAlpha(160),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                  ),
                ),
              ),
              if (last > 0 && q.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Material(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => _open(all[last - 1]),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Icon(Icons.bookmark, color: cs.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text('متابعة القراءة: ${all[last - 1].name}',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600, color: cs.onPrimaryContainer)),
                            ),
                            const Icon(Icons.chevron_left),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final sr = list[i];
                    return ListTile(
                      leading: Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(ar(sr.n),
                            style: TextStyle(
                                fontWeight: FontWeight.bold, color: cs.onPrimaryContainer)),
                      ),
                      title: Text(sr.name,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                      subtitle: Text('${sr.meccan ? 'مكية' : 'مدنية'} • ${ar(sr.ayahs.length)} آية'),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => _open(sr),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class QuranReader extends StatefulWidget {
  final Store s;
  final Surah surah;
  const QuranReader(this.s, this.surah, {super.key});
  @override
  State<QuranReader> createState() => _QuranReaderState();
}

class _QuranReaderState extends State<QuranReader> {
  int? sel;

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _play() async {
    final s = widget.s;
    try {
      final rs = await Reciters.load();
      final (r, m) = Reciters.resolve(rs, s);
      if (s.reciterId != r.id || s.moshafId != m.id) {
        s.set(() {
          s.reciterId = r.id;
          s.moshafId = m.id;
          s.reciterName = r.name;
        });
      }
      if (!m.surahs.contains(widget.surah.n)) {
        _msg('هذه السورة غير متوفرة بصوت ${r.name} في هذه الرواية');
        return;
      }
      await qplayer.play(widget.surah.n, r.name, m.server);
    } catch (_) {
      _msg('تعذّر تحميل قائمة القرّاء');
    }
  }

  void _reciters() =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => ReciterPage(widget.s)));

  void _tasmee() {
    qplayer.stop();
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => TasmeePage(widget.s, widget.surah, sel ?? 0)));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sr = widget.surah;
    final s = widget.s;
    final bsm = sr.n != 1 && sr.n != 9;
    return Scaffold(
      appBar: AppBar(
        title: Text(sr.name),
        centerTitle: true,
        actions: [
          IconButton(
              tooltip: 'القرّاء',
              icon: const Icon(Icons.record_voice_over_outlined),
              onPressed: _reciters),
          IconButton(tooltip: 'تسميع', icon: const Icon(Icons.mic_none), onPressed: _tasmee),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: sr.ayahs.length + 1,
        itemBuilder: (_, i) {
          if (i == 0) {
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [cs.primary, Color.alphaBlend(cs.tertiary.withAlpha(110), cs.primary)],
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  Text(sr.name,
                      style: TextStyle(
                          fontFamily: quranFont,
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                          color: cs.onPrimary)),
                  const SizedBox(height: 4),
                  Text('${sr.meccan ? 'مكية' : 'مدنية'} • ${ar(sr.ayahs.length)} آية',
                      style: TextStyle(fontSize: 13, color: cs.onPrimary.withAlpha(220))),
                  if (bsm) ...[
                    const SizedBox(height: 12),
                    Text('بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                        style: TextStyle(
                            fontFamily: quranFont, fontSize: 26, color: cs.onPrimary)),
                  ],
                ],
              ),
            );
          }
          final idx = i - 1;
          final a = sr.ayahs[idx];
          final selected = sel == idx;
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(
              color: selected ? cs.primaryContainer.withAlpha(150) : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => sel = selected ? null : idx),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(text: a.text),
                        TextSpan(
                          text: ' ﴿${ar(idx + 1)}﴾',
                          style: TextStyle(color: cs.primary, fontSize: 22 * s.textScale),
                        ),
                      ]),
                      textAlign: TextAlign.justify,
                      style: TextStyle(
                          fontFamily: quranFont,
                          fontSize: 26 * s.textScale,
                          height: 2.0,
                          color: cs.onSurface),
                    ),
                    if (selected)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TextButton.icon(
                            onPressed: _tasmee,
                            icon: const Icon(Icons.mic_none),
                            label: const Text('تسميع من هنا'),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: a.text));
                              _msg('تم نسخ الآية');
                            },
                            icon: const Icon(Icons.copy),
                            label: const Text('نسخ'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: Listenable.merge([qplayer, s]),
        builder: (context, _) {
          final mine = qplayer.surah == sr.n;
          final dur = mine ? qplayer.dur : Duration.zero;
          final pos = mine ? qplayer.pos : Duration.zero;
          final busy = mine && qplayer.loading;
          return Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainer,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (mine && dur.inMilliseconds > 0)
                      Row(
                        children: [
                          Text(_fmt(pos), style: const TextStyle(fontSize: 12)),
                          Expanded(
                            child: Slider(
                              value: pos.inMilliseconds
                                  .clamp(0, dur.inMilliseconds)
                                  .toDouble(),
                              max: dur.inMilliseconds.toDouble(),
                              onChanged: (v) => qplayer.seek(Duration(milliseconds: v.round())),
                            ),
                          ),
                          Text(_fmt(dur), style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    if (mine && qplayer.error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(qplayer.error!,
                            style: TextStyle(fontSize: 12, color: cs.error)),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _reciters,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('القارئ',
                                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                                Text(
                                  s.reciterName.isEmpty ? 'اضغط لاختيار القارئ' : s.reciterName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                        IconButton.filled(
                          iconSize: 30,
                          onPressed: busy
                              ? null
                              : () {
                                  if (mine && (qplayer.playing || dur.inMilliseconds > 0)) {
                                    qplayer.toggle();
                                  } else {
                                    _play();
                                  }
                                },
                          icon: busy
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(strokeWidth: 3))
                              : Icon(mine && qplayer.playing ? Icons.pause : Icons.play_arrow),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ReciterPage extends StatefulWidget {
  final Store s;
  const ReciterPage(this.s, {super.key});
  @override
  State<ReciterPage> createState() => _ReciterPageState();
}

class _ReciterPageState extends State<ReciterPage> {
  List<Reciter>? all;
  String q = '';
  bool refreshing = false;

  @override
  void initState() {
    super.initState();
    Reciters.load().then((v) {
      if (mounted) setState(() => all = v);
    });
  }

  void _pick(Reciter r, Moshaf m) {
    widget.s.set(() {
      widget.s.reciterId = r.id;
      widget.s.moshafId = m.id;
      widget.s.reciterName = r.name;
    });
    Navigator.pop(context);
  }

  void _choose(Reciter r) {
    if (r.moshafs.length == 1) {
      _pick(r, r.moshafs.first);
      return;
    }
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(r.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          for (final m in r.moshafs)
            ListTile(
              title: Text(m.name),
              subtitle: Text('${m.surahs.length} سورة'),
              onTap: () {
                Navigator.pop(ctx);
                _pick(r, m);
              },
            ),
        ],
      ),
    );
  }

  Future<void> _refresh() async {
    setState(() => refreshing = true);
    final ok = await Reciters.refresh();
    final rs = await Reciters.load();
    if (!mounted) return;
    setState(() {
      refreshing = false;
      all = rs;
    });
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ok ? 'تم تحديث القائمة' : 'تعذّر التحديث، تم استخدام القائمة المحفوظة')));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final nq = norm(q);
    final list = (all ?? []).where((r) => nq.isEmpty || norm(r.name).contains(nq)).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('القرّاء'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'تحديث القائمة',
            icon: refreshing
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh),
            onPressed: refreshing ? null : _refresh,
          ),
        ],
      ),
      body: all == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: TextField(
                    onChanged: (v) => setState(() => q = v),
                    decoration: InputDecoration(
                      hintText: 'ابحث عن قارئ',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: cs.surfaceContainerHighest.withAlpha(160),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text('${ar(list.length)} قارئ',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final r = list[i];
                      final on = r.id == widget.s.reciterId;
                      return ListTile(
                        selected: on,
                        leading: CircleAvatar(
                          backgroundColor: cs.primaryContainer,
                          child: Text(r.name.substring(0, 1),
                              style: TextStyle(color: cs.onPrimaryContainer)),
                        ),
                        title: Text(r.name),
                        subtitle: Text(r.moshafs.length > 1
                            ? '${ar(r.moshafs.length)} روايات ومصاحف'
                            : r.moshafs.first.name),
                        trailing: on ? Icon(Icons.check_circle, color: cs.primary) : null,
                        onTap: () => _choose(r),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
