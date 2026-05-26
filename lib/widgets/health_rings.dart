import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Samsung Health–inspired concentric activity rings.
class HealthActivityRings extends StatelessWidget {
  const HealthActivityRings({
    super.key,
    required this.move, // 0–1
    required this.exercise,
    required this.steps,
    this.size = 220,
    this.center,
  });

  final double move;
  final double exercise;
  final double steps;
  final double size;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingsPainter(
          move: move.clamp(0, 1),
          exercise: exercise.clamp(0, 1),
          steps: steps.clamp(0, 1),
        ),
        child: Center(child: center),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter({
    required this.move,
    required this.exercise,
    required this.steps,
  });

  final double move;
  final double exercise;
  final double steps;

  void _arc(Canvas canvas, Offset c, double r, double width, double pct, Color color) {
    final track = Paint()
      ..color = color.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi,
      false,
      track,
    );

    final fg = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * pct,
      false,
      fg,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final maxR = size.width / 2 - 8;
    // Outer: steps (teal), mid: move/calories (coral), inner: exercise (indigo)
    _arc(canvas, c, maxR - 4, 14, steps, const Color(0xFF00C9A7));
    _arc(canvas, c, maxR - 26, 14, move, const Color(0xFFFF6B6B));
    _arc(canvas, c, maxR - 48, 14, exercise, const Color(0xFF6C5CE7));
  }

  @override
  bool shouldRepaint(covariant _RingsPainter oldDelegate) {
    return oldDelegate.move != move ||
        oldDelegate.exercise != exercise ||
        oldDelegate.steps != steps;
  }
}
