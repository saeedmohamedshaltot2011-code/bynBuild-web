import 'package:flutter/material.dart';
import 'hijri.dart';
import 'memory_page.dart';
import 'quran.dart' show ar;
import 'store.dart';
import 'tools_common.dart';
import 'tools_misc.dart';
import 'tools_worship.dart';

class StatsPage extends StatelessWidget {
  final Store s;
  const StatsPage(this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final now = DateTime.now();
        final goal = s.dailyGoal < 1 ? 1 : s.dailyGoal;
        int cnt(DateTime x) => dkey(x) == dkey(now) ? s.today : (s.hist[dkey(x)] ?? 0);
        final last7 = [for (var i = 6; i >= 0; i--) now.subtract(Duration(days: i))];
        var mx = goal;
        for (final d in last7) {
          if (cnt(d) > mx) mx = cnt(d);
        }
        var streak = 0;
        var d = DateTime(now.year, now.month, now.day);
        if (cnt(d) >= goal) streak++;
        d = d.subtract(const Duration(days: 1));
        while (streak < 3650 && cnt(d) >= goal) {
          streak++;
          d = d.subtract(const Duration(days: 1));
        }
        var strong = 0;
        s.mem.forEach((k, v) {
          if (v.isNotEmpty && v[0] >= 2) strong++;
        });
        final pmask = (getMap(s, 'ptrack')[dkey(now)] as int?) ?? 0;
        var prayers = 0;
        for (var i = 0; i < 5; i++) {
          if (pmask & (1 << i) != 0) prayers++;
        }
        final fasts = getList(s, 'fast').length;
        final v = (s.today / goal).clamp(0.0, 1.0).toDouble();

        Widget box(IconData icon, String label, String value) => Container(
              width: (MediaQuery.of(context).size.width - 32 - 20) / 3,
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withAlpha(215),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: cs.tertiary.withAlpha(110)),
              ),
              child: Column(
                children: [
                  Icon(icon, color: cs.tertiary),
                  const SizedBox(height: 6),
                  Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  Text(label,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                ],
              ),
            );

        Widget link(IconData icon, String title, Widget page) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: cs.surfaceContainerHighest.withAlpha(200),
                borderRadius: BorderRadius.circular(18),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  leading: Icon(icon, color: cs.primary),
                  title: Text(title),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
                ),
              ),
            );

        return Scaffold(
          appBar: AppBar(title: const Text('الإحصائيات')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              panel(
                context,
                Row(
                  children: [
                    SizedBox(
                      width: 118,
                      height: 118,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: v,
                              strokeWidth: 11,
                              backgroundColor: cs.outlineVariant.withAlpha(140),
                              color: v >= 1 ? cs.tertiary : cs.primary,
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(ar(s.today),
                                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                              Text('من ${ar(goal)}',
                                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('تسبيح اليوم',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text(
                            s.today >= goal
                                ? 'أتممت هدفك اليومي، بارك الله فيك'
                                : 'باقي ${ar(goal - s.today)} لتحقيق هدفك',
                            style: TextStyle(color: cs.onSurfaceVariant, height: 1.5),
                          ),
                          const SizedBox(height: 6),
                          Text('${ar(streak)} يوم متتالٍ',
                              style: TextStyle(color: cs.tertiary, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              panel(
                context,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('آخر ٧ أيام', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 150,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final day in last7)
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(ar(cnt(day)), style: const TextStyle(fontSize: 10)),
                                  const SizedBox(height: 4),
                                  Container(
                                    width: 20,
                                    height: (cnt(day) / mx * 100).clamp(4.0, 100.0).toDouble(),
                                    decoration: BoxDecoration(
                                      color: cnt(day) >= goal ? cs.tertiary : cs.primary.withAlpha(170),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(weekdaysAr[day.weekday - 1].substring(0, 2),
                                      style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  box(Icons.touch_app, 'إجمالي التسبيح', ar(s.total)),
                  box(Icons.psychology, 'آيات متقنة', ar(strong)),
                  box(Icons.menu_book, 'ورد اليوم', s.wirdDone ? 'تم' : '${ar(s.wirdCount)}/${ar(s.wirdPages)}'),
                  box(Icons.access_time, 'صلوات اليوم', '${ar(prayers)}/٥'),
                  box(Icons.no_food, 'أيام صيام', ar(fasts)),
                  box(Icons.flag, 'سلسلة الهدف', ar(streak)),
                ],
              ),
              const SizedBox(height: 16),
              link(Icons.emoji_events, 'الإنجازات', AchievementsPage(s)),
              link(Icons.pie_chart, 'الأكثر تسبيحًا', TasbihStatsPage(s)),
              link(Icons.insights, 'سجل الحفظ', MemoryPage(s)),
              link(Icons.checklist, 'متتبّع الصلوات', PrayerTrackerPage(s)),
            ],
          ),
        );
      },
    );
  }
}
