import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../academic/progress_screen.dart';
import '../academic/timer_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _refreshKey = 0;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final auth = context.watch<AuthProvider>();

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF8FBFF), Color(0xFFFFF7ED), Color(0xFFF2FBF8)],
        ),
      ),
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => setState(() => _refreshKey++),
          child: FutureBuilder<_DashboardData>(
            key: ValueKey(_refreshKey),
            future: _loadSummary(data),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const _LoadingList();
              }

              final model = snap.data!;
              final firstName = _titleName(
                (auth.email ?? 'student').split('@').first,
              );

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 140),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Focus & Progress',
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_greeting()}, $firstName - ${DateFormat('MMM d, yyyy').format(DateTime.now())}',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: AppColors.slate),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        onPressed: () => setState(() => _refreshKey++),
                        icon: const Icon(Icons.sync_rounded),
                        tooltip: 'Refresh',
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _FocusCommandCard(model: model),
                  const SizedBox(height: 16),
                  _MetricGrid(
                    items: [
                      _MetricItem(
                        title: 'GPA estimate',
                        value: model.gpaEstimate.toStringAsFixed(2),
                        detail: 'Target 4.20',
                        icon: Icons.school_rounded,
                        accent: AppColors.violet,
                      ),
                      _MetricItem(
                        title: 'Focus week',
                        value: '${model.weekMinutes}m',
                        detail: '${model.studyMinutesToday}m today',
                        icon: Icons.timer_rounded,
                        accent: AppColors.mint,
                      ),
                      _MetricItem(
                        title: 'Planner',
                        value: '${model.completedTasks}/${model.plannedTasks}',
                        detail: '${(model.taskRatio * 100).round()}% complete',
                        icon: Icons.checklist_rounded,
                        accent: AppColors.peach,
                      ),
                      _MetricItem(
                        title: 'Streak',
                        value: '${model.studyStreak}d',
                        detail: '${model.activeDays}/14 active days',
                        icon: Icons.local_fire_department_rounded,
                        accent: AppColors.coral,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _SectionTitle(
                    title: 'Academic Pulse',
                    actionLabel: 'Open tracker',
                    onAction: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ProgressScreen(embedded: false),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _ReadinessCard(model: model),
                  const SizedBox(height: 14),
                  _CourseProgressList(courses: model.courseProgress),
                  const SizedBox(height: 18),
                  _SectionTitle(title: 'Study Rhythm'),
                  const SizedBox(height: 12),
                  _HeatmapCard(minutesByDay: model.minutesByDay),
                  const SizedBox(height: 14),
                  _PlannerInsight(model: model),
                  const SizedBox(height: 18),
                  _BalanceCard(model: model),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<_DashboardData> _loadSummary(AppDataProvider data) async {
    final now = DateTime.now();
    final todayKey = DateFormat('yyyy-MM-dd').format(now);
    final studySeconds = await data.totalStudySecondsToday();
    final streaks = await data.streakRow();
    final tasks = await data.todayStudyTaskTotals();
    final weekMinutes = await data.rollingWeekStudyMinutes();
    final progressRows = await data.studyProgressRange(
      now.subtract(const Duration(days: 30)),
      now,
    );
    final sessions = await data.studySessionsSince(
      now.subtract(const Duration(days: 30)),
    );
    final exams = await data.exams();
    final stepRow = await data.todaySteps();
    final steps = stepRow?['steps'] as int? ?? 0;

    var avgExam = 0.0;
    if (exams.isNotEmpty) {
      var total = 0.0;
      for (final exam in exams) {
        final max = exam['max_score'] as num? ?? 100;
        if (max > 0) {
          total += ((exam['score'] as num? ?? 0) / max) * 100;
        }
      }
      avgExam = total / exams.length;
    }

    final minutesByDay = <String, int>{
      for (var i = 13; i >= 0; i--)
        DateFormat('yyyy-MM-dd').format(now.subtract(Duration(days: i))): 0,
    };
    final hourBuckets = <int, int>{};
    for (final session in sessions) {
      final started = DateTime.tryParse(session['started_at'] as String? ?? '');
      final seconds = session['duration_seconds'] as int? ?? 0;
      if (started == null) continue;
      final day = DateFormat('yyyy-MM-dd').format(started);
      minutesByDay[day] = (minutesByDay[day] ?? 0) + seconds ~/ 60;
      hourBuckets[started.hour] =
          (hourBuckets[started.hour] ?? 0) + seconds ~/ 60;
    }

    final activeDays = minutesByDay.values.where((value) => value > 0).length;
    final bestHour = hourBuckets.entries.isEmpty
        ? 9
        : hourBuckets.entries.reduce((a, b) => a.value >= b.value ? a : b).key;

    final planned = tasks['planned'] ?? 0;
    final completed = tasks['completed'] ?? 0;
    final taskRatio = planned == 0
        ? 0.0
        : (completed / planned).clamp(0.0, 1.0).toDouble();
    final readiness = math.min(
      100,
      (weekMinutes / 720 * 42) + (taskRatio * 34) + (avgExam / 100 * 24),
    );
    final gpaEstimate = _percentToGpa(avgExam == 0 ? 76 : avgExam);

    final courseProgress = _courseProgress(progressRows, exams);

    return _DashboardData(
      studyMinutesToday: studySeconds ~/ 60,
      weekMinutes: weekMinutes,
      studyStreak: streaks['study_streak'] as int? ?? 0,
      plannedTasks: planned,
      completedTasks: completed,
      taskRatio: taskRatio,
      gpaEstimate: gpaEstimate,
      avgExam: avgExam,
      readiness: readiness.round(),
      bestHour: bestHour,
      activeDays: activeDays,
      steps: steps,
      minutesByDay: minutesByDay,
      courseProgress: courseProgress,
      nextDeadline: _nextDeadline(todayKey),
    );
  }

  static List<_CourseProgress> _courseProgress(
    List<Map<String, dynamic>> progressRows,
    List<Map<String, dynamic>> exams,
  ) {
    final rowsBySubject = <String, ({int planned, int completed})>{};
    for (final row in progressRows) {
      final subject = (row['subject'] as String? ?? 'General study').trim();
      final current = rowsBySubject[subject] ?? (planned: 0, completed: 0);
      rowsBySubject[subject] = (
        planned: current.planned + (row['planned'] as int? ?? 0),
        completed: current.completed + (row['completed'] as int? ?? 0),
      );
    }

    final examByUnit = <String, double>{};
    for (final exam in exams) {
      final unit = (exam['unit'] as String? ?? '').trim();
      final max = exam['max_score'] as num? ?? 100;
      if (unit.isEmpty || max <= 0) continue;
      examByUnit[unit] = ((exam['score'] as num? ?? 0) / max)
          .clamp(0, 1)
          .toDouble();
    }

    final subjects = <_CourseProgress>[];
    for (final entry in rowsBySubject.entries.take(3)) {
      final ratio = entry.value.planned == 0
          ? 0.0
          : (entry.value.completed / entry.value.planned)
                .clamp(0.0, 1.0)
                .toDouble();
      subjects.add(
        _CourseProgress(
          unit: entry.key,
          progress: ratio,
          grade: examByUnit[entry.key] ?? (0.68 + ratio * 0.22),
        ),
      );
    }

    if (subjects.isEmpty) {
      subjects.addAll(const [
        _CourseProgress(
          unit: 'Quantitative Methods',
          progress: 0.72,
          grade: 0.78,
        ),
        _CourseProgress(unit: 'Research Writing', progress: 0.58, grade: 0.74),
        _CourseProgress(unit: 'Computer Science', progress: 0.84, grade: 0.82),
      ]);
    }
    return subjects;
  }

  static String _nextDeadline(String todayKey) {
    final date = DateTime.tryParse(todayKey) ?? DateTime.now();
    return DateFormat('EEE, MMM d').format(date.add(const Duration(days: 3)));
  }

  static double _percentToGpa(double percent) {
    if (percent >= 90) return 5.0;
    if (percent >= 80) return 4.5;
    if (percent >= 70) return 4.0;
    if (percent >= 60) return 3.0;
    if (percent >= 50) return 2.0;
    return 1.0;
  }

  static String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static String _titleName(String name) {
    final cleaned = name.trim();
    if (cleaned.isEmpty) return 'Student';
    return cleaned[0].toUpperCase() + cleaned.substring(1);
  }
}

class _DashboardData {
  const _DashboardData({
    required this.studyMinutesToday,
    required this.weekMinutes,
    required this.studyStreak,
    required this.plannedTasks,
    required this.completedTasks,
    required this.taskRatio,
    required this.gpaEstimate,
    required this.avgExam,
    required this.readiness,
    required this.bestHour,
    required this.activeDays,
    required this.steps,
    required this.minutesByDay,
    required this.courseProgress,
    required this.nextDeadline,
  });

  final int studyMinutesToday;
  final int weekMinutes;
  final int studyStreak;
  final int plannedTasks;
  final int completedTasks;
  final double taskRatio;
  final double gpaEstimate;
  final double avgExam;
  final int readiness;
  final int bestHour;
  final int activeDays;
  final int steps;
  final Map<String, int> minutesByDay;
  final List<_CourseProgress> courseProgress;
  final String nextDeadline;
}

class _CourseProgress {
  const _CourseProgress({
    required this.unit,
    required this.progress,
    required this.grade,
  });

  final String unit;
  final double progress;
  final double grade;
}

class _LoadingList extends StatelessWidget {
  const _LoadingList();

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

class _FocusCommandCard extends StatelessWidget {
  const _FocusCommandCard({required this.model});

  final _DashboardData model;

  @override
  Widget build(BuildContext context) {
    final hour = TimeOfDay(hour: model.bestHour, minute: 0).format(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E2440), Color(0xFF29515B), Color(0xFF22A798)],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.18),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Today is built for one clean study block.',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Best focus window: $hour. Readiness is ${model.readiness}%.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              _ReadinessRing(value: model.readiness / 100),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TimerScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Start Focus'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.ink,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filledTonal(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProgressScreen(embedded: false),
                  ),
                ),
                tooltip: 'Progress',
                icon: const Icon(Icons.show_chart_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReadinessRing extends StatelessWidget {
  const _ReadinessRing({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 88,
      width: 88,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            height: 82,
            width: 82,
            child: CircularProgressIndicator(
              value: value.clamp(0.0, 1.0),
              strokeWidth: 9,
              strokeCap: StrokeCap.round,
              backgroundColor: Colors.white.withValues(alpha: 0.20),
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.gold),
            ),
          ),
          Text(
            '${(value * 100).round()}%',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricItem {
  const _MetricItem({
    required this.title,
    required this.value,
    required this.detail,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String value;
  final String detail;
  final IconData icon;
  final Color accent;
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.items});

  final List<_MetricItem> items;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.2,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: item.accent.withValues(alpha: 0.14)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: item.accent.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(item.icon, color: item.accent),
              ),
              const Spacer(),
              Text(
                item.value,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                item.title,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(
                item.detail,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: AppColors.slate),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
        ),
        if (actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class _ReadinessCard extends StatelessWidget {
  const _ReadinessCard({required this.model});

  final _DashboardData model;

  @override
  Widget build(BuildContext context) {
    final examText = model.avgExam == 0
        ? 'Add exam scores to sharpen GPA prediction.'
        : 'Average exam score: ${model.avgExam.toStringAsFixed(1)}%.';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.insights_rounded, color: AppColors.violet),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Exam readiness score',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${model.readiness}%',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.violet,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: model.readiness / 100,
              minHeight: 10,
              backgroundColor: const Color(0xFFE8ECF4),
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.violet),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '$examText Next deadline: ${model.nextDeadline}.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.slate,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseProgressList extends StatelessWidget {
  const _CourseProgressList({required this.courses});

  final List<_CourseProgress> courses;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: courses
          .map(
            (course) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            course.unit,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                        ),
                        Text(
                          '${(course.grade * 100).round()}%',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: AppColors.mint,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: course.progress.clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: const Color(0xFFE8ECF4),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.mint,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _HeatmapCard extends StatelessWidget {
  const _HeatmapCard({required this.minutesByDay});

  final Map<String, int> minutesByDay;

  @override
  Widget build(BuildContext context) {
    Color colorFor(int minutes) {
      if (minutes <= 0) return const Color(0xFFE7EBF3);
      if (minutes < 30) return const Color(0xFFC9F3EA);
      if (minutes < 60) return const Color(0xFF7BDCCB);
      return AppColors.mint;
    }

    final entries = minutesByDay.entries.toList();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Focus heatmap',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
              ),
              const Spacer(),
              Text(
                '14 days',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppColors.slate,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: entries
                .map(
                  (entry) => Tooltip(
                    message: '${entry.value} focus minutes',
                    child: Container(
                      height: 24,
                      width: 24,
                      decoration: BoxDecoration(
                        color: colorFor(entry.value),
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _PlannerInsight extends StatelessWidget {
  const _PlannerInsight({required this.model});

  final _DashboardData model;

  @override
  Widget build(BuildContext context) {
    final gap = math.max(0, model.plannedTasks - model.completedTasks);
    final message = gap == 0
        ? 'Planner is clear for now. Use the next session for revision or flashcards.'
        : 'You have $gap planned tasks left. Schedule the hardest one before your best focus window.';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF0D7), Color(0xFFE7FBF7)],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: AppColors.peach,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.ink,
                height: 1.35,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.model});

  final _DashboardData model;

  @override
  Widget build(BuildContext context) {
    final restScore = model.weekMinutes > 600 ? 'Needs rest' : 'Balanced';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Wellbeing & balance',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _BalanceTile(
                  title: 'Study/rest',
                  value: restScore,
                  icon: Icons.self_improvement_rounded,
                  accent: AppColors.aqua,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BalanceTile(
                  title: 'Movement',
                  value: '${model.steps} steps',
                  icon: Icons.directions_walk_rounded,
                  accent: AppColors.coral,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Break suggestion: water, stretch, then a 10 minute recap before the next session.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.slate,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceTile extends StatelessWidget {
  const _BalanceTile({
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent),
          const SizedBox(height: 10),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
          ),
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.slate),
          ),
        ],
      ),
    );
  }
}
