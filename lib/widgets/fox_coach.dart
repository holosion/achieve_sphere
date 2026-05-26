import 'package:flutter/material.dart';

import 'mascot_sphere.dart';

/// Where the coach appears — tweaks copy toward study vs movement.
enum CoachZone { home, academic, fitness }

/// Motivational fox coach: pushes the user toward goals with context-aware lines.
class FoxCoachBanner extends StatelessWidget {
  const FoxCoachBanner({
    super.key,
    required this.energy,
    this.zone = CoachZone.home,
    this.compact = false,
    this.subtitle,
  });

  final double energy;
  final CoachZone zone;
  final bool compact;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final e = energy.clamp(0.0, 1.0);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final lines = _linesFor(zone, e);
    final title = lines.$1;
    final body = subtitle ?? lines.$2;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            primary.withValues(alpha: 0.22),
            theme.colorScheme.secondary.withValues(alpha: 0.12),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: primary.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MascotSphere(energy: e, diameter: compact ? 88 : 108),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    body,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.35,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.88),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: e,
                      minHeight: 6,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Momentum ${(e * 100).round()}% — keep climbing!',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// (title, body)
  (String, String) _linesFor(CoachZone zone, double e) {
    switch (zone) {
      case CoachZone.academic:
        if (e < 0.35) {
          return (
            'Let’s lock in a win',
            'Open the timer for 25 focused minutes — your fox is waiting to celebrate when you hit “Stop & log”.'
          );
        }
        if (e < 0.7) {
          return (
            'You’re heating up',
            'Add one more task to your progress tracker today — small wins stack into exam confidence.'
          );
        }
        return (
          'Scholar mode: on',
          'You’re crushing consistency. Peek at Exams & analytics and ride this streak into the next test.'
        );
      case CoachZone.fitness:
        if (e < 0.35) {
          return (
            'Move a little — feel a lot',
            'A short walk or quick log counts. Your rings light up faster than you think.'
          );
        }
        if (e < 0.7) {
          return (
            'Nice rhythm',
            'Stack active minutes and steps — you’re building the same discipline you use in study.'
          );
        }
        return (
          'Power day',
          'Balance a light stretch or workout with hydration and meals — recovery is part of the win.'
        );
      case CoachZone.home:
        if (e < 0.35) {
          return (
            'Hey — I’m here with you',
            'Pick one tiny win: a timer session or a walk. I’ll cheer louder as your momentum rises.'
          );
        }
        if (e < 0.7) {
          return (
            'Love the effort',
            'Tie study streaks to movement today — your brain and body share the same trophy case.'
          );
        }
        return (
          'You’re glowing',
            'This is what AchieveSphere is for — stay consistent and watch the graph bend your way.'
        );
    }
  }
}
