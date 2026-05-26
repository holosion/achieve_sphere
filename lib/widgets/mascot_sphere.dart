import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Fox-style mascot inside a blue→gold gradient sphere; energy 0–1 drives animation.
class MascotSphere extends StatefulWidget {
  const MascotSphere({
    super.key,
    required this.energy,
    this.diameter = 120,
  });

  final double energy;
  final double diameter;

  @override
  State<MascotSphere> createState() => _MascotSphereState();
}

class _MascotSphereState extends State<MascotSphere>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.energy.clamp(0.0, 1.0);
    final scale = 0.92 + e * 0.12;
    final glow = 8 + e * 20;

    final d = widget.diameter;
    final iconSize = d * 0.46;

    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final bounce = math.sin(_c.value * math.pi) * 0.04 * e;
        return Transform.translate(
          offset: Offset(0, -bounce * 40),
          child: Transform.scale(
            scale: scale + bounce,
            child: child,
          ),
        );
      },
      child: Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: AppColors.gold.withValues(alpha: 0.25 + e * 0.35),
              blurRadius: glow,
              spreadRadius: e * 2,
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [
              Color.lerp(AppColors.blueAccent, Colors.blue.shade900, 1 - e)!,
              Color.lerp(AppColors.gold, AppColors.goldLight, e)!,
            ],
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.pets_rounded,
              size: iconSize,
              color: Color.lerp(
                Colors.white.withValues(alpha: 0.55),
                Colors.white,
                e,
              ),
            ),
            Positioned(
              right: d * 0.23,
              top: d * 0.30,
              child: Container(
                width: d * 0.06,
                height: d * 0.06,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.35 + e * 0.5),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
