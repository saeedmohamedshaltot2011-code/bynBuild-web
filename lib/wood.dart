import 'dart:math';
import 'package:flutter/material.dart';

/// طبقة خفيفة تعطي التطبيق ملمس الخشب (عروق وتعتيم أطراف) فوق كل الشاشات
class WoodOverlay extends StatelessWidget {
  final Widget child;
  const WoodOverlay({required this.child, super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        IgnorePointer(
          child: RepaintBoundary(child: CustomPaint(painter: WoodPainter(dark))),
        ),
      ],
    );
  }
}

class WoodPainter extends CustomPainter {
  final bool dark;
  WoodPainter(this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = Random(11);
    final ink = dark ? const Color(0xFFFFE9C8) : const Color(0xFF4A2F18);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final count = (size.height / 14).round();
    for (var i = 0; i < count; i++) {
      final y = rnd.nextDouble() * size.height;
      final amp = 3 + rnd.nextDouble() * 12;
      final ph = rnd.nextDouble() * 6.28;
      final fr = 70 + rnd.nextDouble() * 80;
      line.color = ink.withAlpha(5 + rnd.nextInt(9));
      line.strokeWidth = 0.5 + rnd.nextDouble() * 1.4;
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= size.width + 24; x += 24) {
        path.lineTo(x, y + sin(x / fr + ph) * amp + sin(x / 31 + ph * 2) * amp * 0.2);
      }
      canvas.drawPath(path, line);
    }
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 1.15,
          colors: [Colors.transparent, Colors.black.withAlpha(dark ? 70 : 34)],
          stops: const [0.62, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(WoodPainter o) => o.dark != dark;
}
