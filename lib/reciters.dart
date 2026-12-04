import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'store.dart';

class Moshaf {
  final int id;
  final String name, server;
  final Set<int> surahs;
  const Moshaf(this.id, this.name, this.server, this.surahs);
}

class Reciter {
  final int id;
  final String name;
  final List<Moshaf> moshafs;
  const Reciter(this.id, this.name, this.moshafs);
}

class Reciters {
  static const url = 'https://www.mp3quran.net/api/v3/reciters?language=ar';
  static List<Reciter>? _mem;

  static List<Reciter> parse(String raw) {
    final list = (jsonDecode(raw) as Map)['reciters'] as List;
    final out = <Reciter>[];
    for (final r in list) {
      final ms = <Moshaf>[];
      for (final m in (r['moshaf'] as List? ?? [])) {
        final server = (m['server'] ?? '').toString();
        if (server.isEmpty) continue;
        final ids = <int>{};
        for (final x in (m['surah_list'] ?? '').toString().split(',')) {
          final v = int.tryParse(x.trim());
          if (v != null) ids.add(v);
        }
        ms.add(Moshaf((m['id'] as num).toInt(), (m['name'] ?? '').toString(), server, ids));
      }
      if (ms.isNotEmpty) out.add(Reciter((r['id'] as num).toInt(), r['name'].toString().trim(), ms));
    }
    return out;
  }

  static Future<List<Reciter>> load() async {
    if (_mem != null) return _mem!;
    _mem = parse(await rootBundle.loadString('assets/reciters.json'));
    return _mem!;
  }

  /// تحديث القائمة من الإنترنت (في الذاكرة فقط)
  static Future<bool> refresh() async {
    try {
      final c = HttpClient();
      final req = await c.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 15));
      final res = await req.close().timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return false;
      final body = await res.transform(utf8.decoder).join();
      final list = parse(body);
      if (list.length < 100) return false;
      _mem = list;
      return true;
    } catch (_) {
      return false;
    }
  }

  static (Reciter, Moshaf) resolve(List<Reciter> rs, Store s) {
    final r = rs.firstWhere(
      (x) => x.id == s.reciterId,
      orElse: () => rs.firstWhere((x) => x.name.contains('العفاسي'), orElse: () => rs.first),
    );
    final m = r.moshafs.firstWhere(
      (x) => x.id == s.moshafId,
      orElse: () => r.moshafs.firstWhere((x) => x.name.contains('حفص'), orElse: () => r.moshafs.first),
    );
    return (r, m);
  }
}

class QuranPlayer extends ChangeNotifier {
  final AudioPlayer _p = AudioPlayer();
  int surah = 0;
  String reciter = '';
  bool playing = false, loading = false;
  String? error;
  Duration pos = Duration.zero, dur = Duration.zero;

  QuranPlayer() {
    _p.onPlayerStateChanged.listen((st) {
      playing = st == PlayerState.playing;
      if (playing) loading = false;
      if (st == PlayerState.completed) pos = Duration.zero;
      notifyListeners();
    });
    _p.onPositionChanged.listen((d) {
      pos = d;
      notifyListeners();
    });
    _p.onDurationChanged.listen((d) {
      dur = d;
      notifyListeners();
    });
  }

  Future<void> play(int n, String name, String server) async {
    final base = server.endsWith('/') ? server : '$server/';
    final link = '$base${n.toString().padLeft(3, '0')}.mp3';
    surah = n;
    reciter = name;
    loading = true;
    error = null;
    pos = Duration.zero;
    dur = Duration.zero;
    notifyListeners();
    try {
      await _p.stop();
      await _p.play(UrlSource(link));
    } catch (_) {
      _fail();
      return;
    }
    Future.delayed(const Duration(seconds: 20), () {
      if (loading && surah == n) _fail();
    });
  }

  void _fail() {
    loading = false;
    playing = false;
    error = 'تعذّر التشغيل، تأكد من اتصالك بالإنترنت';
    notifyListeners();
  }

  Future<void> toggle() async {
    if (playing) {
      await _p.pause();
    } else {
      await _p.resume();
    }
  }

  Future<void> seek(Duration d) => _p.seek(d);

  Future<void> stop() async {
    try {
      await _p.stop();
    } catch (_) {}
    playing = false;
    loading = false;
    pos = Duration.zero;
    notifyListeners();
  }
}

final QuranPlayer qplayer = QuranPlayer();
