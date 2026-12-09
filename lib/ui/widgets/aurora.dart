import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Brand gradient with slowly drifting glowing blobs — the "hero" background.
class Aurora extends StatefulWidget {
  const Aurora({super.key, required this.child, this.borderRadius = BorderRadius.zero});

  final Widget child;
  final BorderRadius borderRadius;

  @override
  State<Aurora> createState() => _AuroraState();
}

class _AuroraState extends State<Aurora> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: Brand.gradient),
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: reduceMotion
                    ? CustomPaint(painter: _AuroraPainter(0.2))
                    : AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) => CustomPaint(painter: _AuroraPainter(_controller.value)),
                      ),
              ),
            ),
            widget.child,
          ],
        ),
      ),
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.t);

  final double t;

  static const _blobs = [
    (color: Color(0xFF22D3EE), radius: 0.55, speed: 1.0, phase: 0.0, alpha: 0.32),
    (color: Color(0xFFF472B6), radius: 0.6, speed: -0.7, phase: 2.1, alpha: 0.30),
    (color: Color(0xFF818CF8), radius: 0.5, speed: 0.5, phase: 4.2, alpha: 0.40),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final angle = t * 2 * math.pi;
    for (final blob in _blobs) {
      final a = angle * blob.speed + blob.phase;
      final center = Offset(
        size.width * (0.5 + 0.38 * math.cos(a)),
        size.height * (0.45 + 0.35 * math.sin(a * 1.3)),
      );
      final radius = size.longestSide * blob.radius;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            blob.color.withValues(alpha: blob.alpha),
            blob.color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
    // a soft highlight along the top edge for depth
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.10), Colors.transparent],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_AuroraPainter old) => old.t != t;
}
