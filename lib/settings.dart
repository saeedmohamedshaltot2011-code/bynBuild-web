import 'package:flutter/material.dart';
import 'store.dart';

class SettingsPage extends StatelessWidget {
  final Store s;
  const SettingsPage(this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        return Scaffold(
          appBar: AppBar(title: const Text('الإعدادات'), centerTitle: true),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _Sec('المؤثرات الصوتية', [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تشغيل الصوت عند التسبيح'),
                  value: s.soundOn,
                  onChanged: (v) => s.set(() => s.soundOn = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('صوت خاص عند اكتمال الجولة'),
                  value: s.doneSound,
                  onChanged: (v) {
                    s.set(() => s.doneSound = v);
                    if (v && s.soundOn) s.sfx.complete(s.volume);
                  },
                ),
                const SizedBox(height: 6),
                const Text('نوع الصوت'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (var i = 0; i < Sfx.names.length; i++)
                      ChoiceChip(
                        label: Text(Sfx.names[i]),
                        selected: s.soundType == i,
                        onSelected: (_) {
                          s.set(() => s.soundType = i);
                          s.sfx.tap(i, s.volume);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.volume_down),
                    Expanded(
                      child: Slider(
                        value: s.volume,
                        min: 0.1,
                        max: 1,
                        divisions: 9,
                        label: '${(s.volume * 100).round()}%',
                        onChanged: (v) => s.set(() => s.volume = v),
                        onChangeEnd: (v) => s.sfx.tap(s.soundType, v),
                      ),
                    ),
                    const Icon(Icons.volume_up),
                  ],
                ),
              ]),
              _Sec('الاهتزاز', [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('اهتزاز عند التسبيح'),
                  value: s.haptic,
                  onChanged: (v) => s.set(() => s.haptic = v),
                ),
                if (s.haptic) ...[
                  const Text('قوة الاهتزاز'),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 0, label: Text('خفيف')),
                        ButtonSegment(value: 1, label: Text('متوسط')),
                        ButtonSegment(value: 2, label: Text('قوي')),
                      ],
                      selected: {s.hapticLevel},
                      onSelectionChanged: (v) => s.set(() => s.hapticLevel = v.first),
                    ),
                  ),
                ],
              ]),
              _Sec('المظهر', [
                const Text('الوضع'),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('تلقائي')),
                      ButtonSegment(value: 1, label: Text('نهاري')),
                      ButtonSegment(value: 2, label: Text('ليلي')),
                    ],
                    selected: {s.themeMode},
                    onSelectionChanged: (v) => s.set(() => s.themeMode = v.first),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('اللون'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (var i = 0; i < accents.length; i++)
                      GestureDetector(
                        onTap: () => s.set(() => s.accent = i),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: accents[i],
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: s.accent == i ? cs.onSurface : Colors.transparent,
                                width: 3),
                          ),
                          child: s.accent == i
                              ? const Icon(Icons.check, color: Colors.white, size: 20)
                              : null,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Text('حجم نص الذكر'),
                    Expanded(
                      child: Slider(
                        value: s.textScale,
                        min: 0.8,
                        max: 1.3,
                        divisions: 5,
                        onChanged: (v) => s.set(() => s.textScale = v),
                      ),
                    ),
                  ],
                ),
              ]),
              _Sec('البيانات', [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.delete_sweep_outlined),
                  title: const Text('مسح كل العدّادات'),
                  subtitle: const Text('يصفّر الأعداد والإجمالي ويُبقي أذكارك وإعداداتك'),
                  onTap: () => showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('مسح كل العدّادات'),
                      content: const Text('سيتم تصفير جميع الأعداد. لا يمكن التراجع.'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                        FilledButton(
                          onPressed: () {
                            s.clearData();
                            Navigator.pop(ctx);
                          },
                          child: const Text('مسح'),
                        ),
                      ],
                    ),
                  ),
                ),
              ]),
              _Sec('حول التطبيق', [
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.info_outline),
                  title: Text('المسبحة الإلكترونية'),
                  subtitle: Text('الإصدار 1.3.0 • يعمل بدون إنترنت'),
                ),
              ]),
            ],
          ),
        );
      },
    );
  }
}

class _Sec extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Sec(this.title, this.children);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withAlpha(150),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: cs.primary)),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}
