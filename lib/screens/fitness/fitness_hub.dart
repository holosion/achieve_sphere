import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import 'activity_screen.dart';
import 'calories_screen.dart';

class FitnessHub extends StatefulWidget {
  const FitnessHub({super.key});

  @override
  State<FitnessHub> createState() => _FitnessHubState();
}

class _FitnessHubState extends State<FitnessHub> {
  int _refresh = 0;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final auth = context.watch<AuthProvider>();

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFF8FBFF),
            Color(0xFFF4F9FF),
            Color(0xFFF2FFFB),
          ],
        ),
      ),
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => setState(() => _refresh++),
          child: FutureBuilder<_FitnessModel>(
            key: ValueKey(_refresh),
            future: _load(data, auth),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const _FitnessLoading();
              }

              final model = snap.data!;
              final stepsProgress = (model.steps / 10000).clamp(0.0, 1.0);

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 140),
                children: [
                  Text(
                    'Fitness Tracker',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      _ModeChip(label: 'Today (Selected)', active: true),
                      SizedBox(width: 10),
                      _ModeChip(label: 'Workouts', active: false),
                      SizedBox(width: 10),
                      _ModeChip(label: 'Nutrition', active: false),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: _StepRing(
                      progress: stepsProgress,
                      steps: model.steps,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _InfoCard(
                          title: 'Active Minutes',
                          value: '${model.activeMinutes}m',
                          accent: AppColors.mint,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _InfoCard(
                          title: 'Calorie Burn',
                          value: '${model.calories} kcal',
                          accent: AppColors.peach,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _WideInfoCard(
                    title: 'Hydration Goal',
                    value: '${model.waterIntake.toStringAsFixed(1)}L / 2.5L',
                    accent: AppColors.aqua,
                    icon: Icons.water_drop_rounded,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _GradientWorkoutButton(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => const ActivityScreen()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _MacroCard(
                          calories: model.calories,
                          goal: model.calorieGoal,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        Container(
                          height: 56,
                          width: 56,
                          decoration: BoxDecoration(
                            color: AppColors.mint.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(Icons.restaurant_menu_rounded, color: AppColors.mint),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Meal logging',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Track calories and nutrition in the meal section.',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: AppColors.slate,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => const CaloriesScreen()),
                          ),
                          child: const Text('Open'),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<_FitnessModel> _load(AppDataProvider data, AuthProvider auth) async {
    final day = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final stepRow = await data.todaySteps();
    final steps = stepRow?['steps'] as int? ?? 0;
    final calories = await data.caloriesForDay(day);
    final activeMinutes = await data.activeMinutesToday();
    final calorieGoal = await auth.getCalorieGoal() ?? 2000;
    final distance = await data.totalDistanceKmDay(day);
    final waterIntake = (steps / 4000).clamp(0.4, 2.5);

    return _FitnessModel(
      steps: steps,
      calories: calories,
      calorieGoal: calorieGoal,
      activeMinutes: activeMinutes,
      distanceKm: distance,
      waterIntake: waterIntake,
    );
  }
}

class _FitnessModel {
  const _FitnessModel({
    required this.steps,
    required this.calories,
    required this.calorieGoal,
    required this.activeMinutes,
    required this.distanceKm,
    required this.waterIntake,
  });

  final int steps;
  final int calories;
  final int calorieGoal;
  final int activeMinutes;
  final double distanceKm;
  final double waterIntake;
}

class _FitnessLoading extends StatelessWidget {
  const _FitnessLoading();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: const [
        SizedBox(height: 180),
        Center(child: CircularProgressIndicator()),
      ],
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.active,
  });

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: active ? AppColors.violet : AppColors.slate,
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 3,
          width: active ? 94 : 40,
          decoration: BoxDecoration(
            color: active ? AppColors.violet : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ],
    );
  }
}

class _StepRing extends StatelessWidget {
  const _StepRing({
    required this.progress,
    required this.steps,
  });

  final double progress;
  final int steps;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 270,
      width: 270,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            height: 240,
            width: 240,
            child: CircularProgressIndicator(
              value: 1,
              strokeWidth: 18,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFFE7EDF5)),
            ),
          ),
          SizedBox(
            height: 240,
            width: 240,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 18,
              strokeCap: StrokeCap.round,
              backgroundColor: Colors.transparent,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.mint),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🦊', style: TextStyle(fontSize: 34)),
              const SizedBox(height: 8),
              Text(
                NumberFormat.decimalPattern().format(steps),
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      letterSpacing: -2,
                    ),
              ),
              Text(
                '/ 10,000 Steps',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.title,
    required this.value,
    required this.accent,
  });

  final String title;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 10),
          Container(
            height: 6,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ],
      ),
    );
  }
}

class _WideInfoCard extends StatelessWidget {
  const _WideInfoCard({
    required this.title,
    required this.value,
    required this.accent,
    required this.icon,
  });

  final String title;
  final String value;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
              ],
            ),
          ),
          Icon(icon, color: accent, size: 34),
        ],
      ),
    );
  }
}

class _GradientWorkoutButton extends StatelessWidget {
  const _GradientWorkoutButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.symmetric(vertical: 26),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.violet, AppColors.mint],
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Center(
          child: Text(
            'Start\nWorkout',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
          ),
        ),
      ),
    );
  }
}

class _MacroCard extends StatelessWidget {
  const _MacroCard({
    required this.calories,
    required this.goal,
  });

  final int calories;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final ratio = goal == 0 ? 0.0 : (calories / goal).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Log Meals',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 88,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  height: 68,
                  width: 68,
                  child: CircularProgressIndicator(
                    value: ratio,
                    strokeWidth: 10,
                    backgroundColor: const Color(0xFFE7EBF3),
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.peach),
                  ),
                ),
                Text(
                  '${(ratio * 100).round()}%',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
              ],
            ),
          ),
          Text(
            '$calories of $goal kcal',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.slate,
                ),
          ),
        ],
      ),
    );
  }
}
