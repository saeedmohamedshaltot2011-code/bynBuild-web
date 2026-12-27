import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'hijri.dart';
import 'prayer.dart';
import 'quran.dart' show ar;
import 'store.dart';

Color _lighten(Color c, double t) => Color.lerp(c, Colors.white, t) ?? c;
Color _darken(Color c, double t) => Color.lerp(c, Colors.black, t) ?? c;

// ====================== مسبحة بالخرز ======================
class BeadsTasbih extends StatefulWidget {
  final Store s;
  const BeadsTasbih(this.s, {super.key});
  @override
  State<BeadsTasbih> createState() => _BeadsTasbihState();
}

class _BeadsTasbihState extends State<BeadsTasbih> with SingleTickerProviderStateMixin {
  static const n = 33;
  late final AnimationController ctl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: 1.0);
  double base = 0;

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  void _tap() {
    widget.s.tap();
    base += 2 * pi / n;
    ctl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = widget.s;
    final w = (MediaQuery.of(context).size.width * 0.88).clamp(260.0, 380.0).toDouble();
    final h = w * 1.12;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      child: SizedBox(
        width: w,
        height: h,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: ctl,
              builder: (context, _) {
                final off = -(1 - Curves.easeOut.transform(ctl.value)) * (2 * pi / n);
                return CustomPaint(
                  size: Size(w, h),
                  painter: _BeadsPainter(base + off, n, cs.primary, cs.tertiary),
                );
              },
            ),
            Positioned(
              top: h * 0.16,
              child: Column(
                children: [
                  SizedBox(
                    width: w * 0.5,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 150),
                        transitionBuilder: (c, a) => ScaleTransition(
                          scale: Tween<double>(begin: 0.8, end: 1).animate(a),
                          child: FadeTransition(opacity: a, child: c),
                        ),
                        child: Text(
                          '${s.inRound}',
                          key: ValueKey(s.count),
                          style: TextStyle(
                              fontSize: 76, fontWeight: FontWeight.bold, color: cs.onSurface),
                        ),
                      ),
                    ),
                  ),
                  if (s.roundDone)
                    Text('اكتملت الجولة',
                        style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold))
                  else if (s.target > 0)
                    Text('من ${ar(s.target)}', style: TextStyle(color: cs.onSurfaceVariant))
                  else
                    Text('تسبيح مفتوح', style: TextStyle(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 4),
                  if (s.target > 0)
                    Text('الجولات: ${ar(s.rounds)}',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BeadsPainter extends CustomPainter {
  final double rot;
  final int n;
  final Color base, gold;
  _BeadsPainter(this.rot, this.n, this.base, this.gold);

  void _bead(Canvas canvas, Offset o, double r, Color c) {
    canvas.drawCircle(o + Offset(r * 0.18, r * 0.3), r, Paint()..color = Colors.black.withAlpha(60));
    final rect = Rect.fromCircle(center: o, radius: r);
    canvas.drawCircle(
      o,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.45),
          radius: 1.0,
          colors: [_lighten(c, 0.55), c, _darken(c, 0.45)],
          stops: const [0, 0.5, 1],
        ).createShader(rect),
    );
    canvas.drawCircle(o + Offset(-r * 0.32, -r * 0.38), r * 0.2, Paint()..color = Colors.white.withAlpha(130));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.46);
    final rad = size.width * 0.385;
    final br = size.width * 0.036;
    canvas.drawCircle(
        c,
        rad,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = _darken(base, 0.4).withAlpha(200));
    for (var i = 0; i < n; i++) {
      final a = pi / 2 + 2 * pi * i / n + rot;
      final o = c + Offset(rad * cos(a), rad * sin(a));
      final spacer = i % (n ~/ 3) == 0;
      _bead(canvas, o, spacer ? br * 1.18 : br, spacer ? gold : base);
    }
    // الرأس والشرّابة
    final head = Offset(c.dx, c.dy + rad);
    _bead(canvas, head, br * 1.55, gold);
    final tassel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = gold;
    final top = head + Offset(0, br * 1.5);
    for (var k = -3; k <= 3; k++) {
      final path = Path()
        ..moveTo(top.dx, top.dy)
        ..quadraticBezierTo(top.dx + k * 4, top.dy + size.height * 0.04,
            top.dx + k * 7, top.dy + size.height * 0.09);
      canvas.drawPath(path, tassel..color = k.isEven ? gold : _darken(gold, 0.25));
    }
    canvas.drawCircle(top, 4, Paint()..color = _darken(gold, 0.3));
  }

  @override
  bool shouldRepaint(_BeadsPainter o) =>
      o.rot != rot || o.base != base || o.gold != gold || o.n != n;
}

// ====================== عدّاد رقمي ======================
class DigitalTasbih extends StatefulWidget {
  final Store s;
  const DigitalTasbih(this.s, {super.key});
  @override
  State<DigitalTasbih> createState() => _DigitalTasbihState();
}

class _DigitalTasbihState extends State<DigitalTasbih> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = widget.s;
    final w = (MediaQuery.of(context).size.width * 0.88).clamp(260.0, 380.0).toDouble();
    const led = Color(0xFF7CFFB2);
    final dots = s.target > 0 && s.target <= 40 ? s.target : 33;
    final filled = s.target == 0
        ? s.inRound % 33
        : (s.target <= 40 ? s.inRound : (s.inRound * 33 / s.target).floor());
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => down = true),
      onTapUp: (_) => setState(() => down = false),
      onTapCancel: () => setState(() => down = false),
      onTap: s.tap,
      child: AnimatedScale(
        scale: down ? 0.97 : 1,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: w,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF16201D), Color(0xFF0A100E)],
            ),
            borderRadius: BorderRadius.circular(34),
            border: Border.all(color: cs.tertiary, width: 3),
            boxShadow: [BoxShadow(color: Colors.black.withAlpha(90), blurRadius: 22, offset: const Offset(0, 10))],
          ),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 22),
                decoration: BoxDecoration(
                  color: const Color(0xFF07130F),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white12),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${s.inRound}'.padLeft(3, '0'),
                    style: TextStyle(
                      fontSize: 92,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 6,
                      color: led,
                      shadows: [Shadow(color: led.withAlpha(180), blurRadius: 18)],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < dots; i++)
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < filled ? led : Colors.white12,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                s.roundDone ? 'اكتملت الجولة' : (s.target > 0 ? 'الهدف ${ar(s.target)}  •  الجولات ${ar(s.rounds)}' : 'تسبيح مفتوح'),
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ====================== شريط التاريخ والصلاة القادمة ======================
class InfoStrip extends StatefulWidget {
  final Store s;
  const InfoStrip(this.s, {super.key});
  @override
  State<InfoStrip> createState() => _InfoStripState();
}

class _InfoStripState extends State<InfoStrip> {
  Timer? _t;
  DateTime now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() => now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final h = hijriFromDate(now, adj: hijriAdjust(widget.s));
    final next = nextPrayer(widget.s, now);
    final left = next.time.difference(now);
    Widget box(IconData icon, String top, String bottom) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withAlpha(200),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: cs.tertiary.withAlpha(110)),
            ),
            child: Row(
              children: [
                Icon(icon, color: cs.tertiary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(top, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      Text(bottom, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    return Row(
      children: [
        box(Icons.calendar_month, '${ar(h.d)} ${hijriMonths[h.m - 1]}', '${weekdaysAr[now.weekday - 1]} • ${ar(h.y)}هـ'),
        const SizedBox(width: 10),
        box(Icons.schedule, 'صلاة ${next.name}',
            '${fmtClock(next.time)} • بعد ${ar(left.inHours)}:${ar(left.inMinutes % 60).padLeft(2, '٠')}'),
      ],
    );
  }
}

// ====================== قرص الخشب (الشكل الافتراضي) ======================
class WoodTasbih extends StatefulWidget {
  final Store s;
  const WoodTasbih(this.s, {super.key});
  @override
  State<WoodTasbih> createState() => _WoodTasbihState();
}

class _WoodTasbihState extends State<WoodTasbih> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final w = (MediaQuery.of(context).size.width * 0.74).clamp(230.0, 330.0).toDouble();
    const cream = Color(0xFFF6EBD8);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => down = true),
      onTapUp: (_) => setState(() => down = false),
      onTapCancel: () => setState(() => down = false),
      onTap: s.tap,
      child: AnimatedScale(
        scale: down ? 0.965 : 1,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: w,
          height: w,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: Colors.black.withAlpha(80), blurRadius: 26, offset: const Offset(0, 14)),
            ],
          ),
          child: ClipOval(
            child: CustomPaint(
              painter: _WoodDiscPainter(down),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: w * 0.62,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 150),
                        transitionBuilder: (c, a) => ScaleTransition(
                          scale: Tween<double>(begin: 0.85, end: 1).animate(a),
                          child: FadeTransition(opacity: a, child: c),
                        ),
                        child: Text(
                          '${s.inRound}',
                          key: ValueKey(s.count),
                          style: TextStyle(
                            fontSize: 104,
                            fontWeight: FontWeight.w500,
                            color: cream,
                            height: 1.05,
                            shadows: [
                              Shadow(color: Colors.black.withAlpha(120), blurRadius: 6, offset: const Offset(0, 2)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Text(
                    s.roundDone ? 'اكتملت الجولة' : 'العدد الحالي',
                    style: TextStyle(fontSize: 18, color: cream.withAlpha(225)),
                  ),
                  SizedBox(height: w * 0.05),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 9),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4A2E1B).withAlpha(200),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFD2A867), width: 1.5),
                    ),
                    child: const Text('تسبيح',
                        style: TextStyle(fontSize: 22, color: cream, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WoodDiscPainter extends CustomPainter {
  final bool pressed;
  _WoodDiscPainter(this.pressed);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.4),
          radius: 1.1,
          colors: [Color(0xFF8B5A38), Color(0xFF6A4125), Color(0xFF3E2414)],
          stops: [0, 0.55, 1],
        ).createShader(rect),
    );
    final rnd = Random(5);
    final g = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 46; i++) {
      final y = rnd.nextDouble() * size.height;
      final amp = 4 + rnd.nextDouble() * 10;
      final ph = rnd.nextDouble() * 6.28;
      final fr = 50 + rnd.nextDouble() * 70;
      g.color = (rnd.nextBool() ? const Color(0xFF2A160A) : const Color(0xFFB98A5E))
          .withAlpha(18 + rnd.nextInt(30));
      g.strokeWidth = 0.6 + rnd.nextDouble() * 1.8;
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= size.width; x += 12) {
        path.lineTo(x, y + sin(x / fr + ph) * amp);
      }
      canvas.drawPath(path, g);
    }
    canvas.drawCircle(
        c,
        r - 7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFD9B26F));
    canvas.drawCircle(
        c,
        r - 16,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFFD9B26F).withAlpha(150));
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.5, -0.7),
          radius: 0.8,
          colors: [Colors.white.withAlpha(46), Colors.transparent],
        ).createShader(rect),
    );
    if (pressed) canvas.drawRect(rect, Paint()..color = Colors.black.withAlpha(35));
  }

  @override
  bool shouldRepaint(_WoodDiscPainter o) => o.pressed != pressed;
}

// ====================== هالة النجوم ======================
class OrbTasbih extends StatefulWidget {
  final Store s;
  const OrbTasbih(this.s, {super.key});
  @override
  State<OrbTasbih> createState() => _OrbTasbihState();
}

class _OrbTasbihState extends State<OrbTasbih> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = widget.s;
    final w = (MediaQuery.of(context).size.width * 0.8).clamp(240.0, 340.0).toDouble();
    final v = s.target == 0 ? (s.inRound % 100) / 100 : s.inRound / s.target;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => down = true),
      onTapUp: (_) => setState(() => down = false),
      onTapCancel: () => setState(() => down = false),
      onTap: s.tap,
      child: AnimatedScale(
        scale: down ? 0.95 : 1,
        duration: const Duration(milliseconds: 90),
        child: SizedBox(
          width: w,
          height: w,
          child: CustomPaint(
            painter: _OrbPainter(v, cs.primary, cs.tertiary),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${s.inRound}',
                    style: const TextStyle(fontSize: 82, fontWeight: FontWeight.w200, color: Colors.white)),
                Text(s.roundDone ? 'اكتملت الجولة' : 'اضغط للتسبيح',
                    style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  final double v;
  final Color a, b;
  _OrbPainter(this.v, this.a, this.b);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 14;
    canvas.drawCircle(
        c,
        r - 6,
        Paint()
          ..color = a.withAlpha(90)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30));
    canvas.drawCircle(
        c,
        r - 22,
        Paint()
          ..shader = RadialGradient(center: const Alignment(-0.3, -0.5), colors: [
            Color.lerp(a, const Color(0xFF0B1022), 0.25) ?? a,
            const Color(0xFF0B1022),
          ]).createShader(Rect.fromCircle(center: c, radius: r - 22)));
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = Colors.white12;
    canvas.drawCircle(c, r, ring);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -pi / 2, 2 * pi * v, false, ring..color = b);
    for (var i = 0; i < 33; i++) {
      final t = -pi / 2 + 2 * pi * i / 33;
      canvas.drawCircle(c + Offset(cos(t), sin(t)) * (r - 14), 2.2,
          Paint()..color = i < v * 33 ? b : Colors.white24);
    }
  }

  @override
  bool shouldRepaint(_OrbPainter o) => o.v != v || o.a != a || o.b != b;
}
