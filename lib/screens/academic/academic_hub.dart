import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/app_data_provider.dart';
import 'exams_screen.dart';
import 'progress_screen.dart';
import 'semesters_screen.dart';
import 'timer_screen.dart';
import 'timetable_screen.dart';

class AcademicHub extends StatefulWidget {
  const AcademicHub({super.key});

  @override
  State<AcademicHub> createState() => _AcademicHubState();
}

class _AcademicHubState extends State<AcademicHub> {
  int tab = 0;
  int _refresh = 0;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF9FBFF), Color(0xFFF5F3FF), Color(0xFFF7FCFB)],
        ),
      ),
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => setState(() => _refresh++),
          child: FutureBuilder<_AcademicModel>(
            key: ValueKey(_refresh),
            future: _loadModel(data),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const _AcademicLoading();
              }
              final model = snap.data!;
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 140),
                children: [
                  Text(
                    'Academic Command Center',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Courses, grades, focus sessions, deadlines, and revision signals in one place.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.slate,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _TabChip(
                        label: 'Planner',
                        selected: tab == 0,
                        onTap: () => setState(() => tab = 0),
                      ),
                      const SizedBox(width: 10),
                      _TabChip(
                        label: 'Analytics',
                        selected: tab == 1,
                        onTap: () => setState(() => tab = 1),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (tab == 0) ...[
                    _TodayPlanCard(model: model),
                    const SizedBox(height: 16),
                    _SectionHeader(
                      title: 'Today\'s Study Missions',
                      subtitle:
                          'Quick tasks generated from your planner activity',
                    ),
                    const SizedBox(height: 12),
                    ...model.tasks.map(
                      (task) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _StudyTaskTile(task: task),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _AutoPlannerCard(
                      weekMinutes: model.weekMinutes,
                      xp: model.xp,
                    ),
                    const SizedBox(height: 16),
                    const _FeatureBlueprintGrid(),
                    const SizedBox(height: 14),
                    _QuickLaunchGrid(
                      items: const [
                        _QuickLaunchItem(
                          title: 'Timetable',
                          icon: Icons.calendar_month_rounded,
                          accent: AppColors.violet,
                          screen: TimetableScreen(),
                        ),
                        _QuickLaunchItem(
                          title: 'Study Timer',
                          icon: Icons.timer_rounded,
                          accent: AppColors.peach,
                          screen: TimerScreen(),
                        ),
                        _QuickLaunchItem(
                          title: 'Exams',
                          icon: Icons.fact_check_rounded,
                          accent: AppColors.mint,
                          screen: ExamsScreen(),
                        ),
                        _QuickLaunchItem(
                          title: 'Semesters',
                          icon: Icons.school_rounded,
                          accent: AppColors.aqua,
                          screen: SemestersScreen(),
                        ),
                      ],
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.violet.withValues(alpha: 0.08),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Progress snapshot',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Your planner is synced with the full Progress Hub below.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: AppColors.slate),
                          ),
                          const SizedBox(height: 16),
                          _MiniStatRow(
                            title: 'Completed',
                            value: '${model.completed}/${model.planned}',
                            accent: AppColors.violet,
                          ),
                          const SizedBox(height: 12),
                          _MiniStatRow(
                            title: 'Weekly focus',
                            value: '${model.weekMinutes}m',
                            accent: AppColors.mint,
                          ),
                          const SizedBox(height: 12),
                          _MiniStatRow(
                            title: 'Current XP',
                            value: '${model.xp}',
                            accent: AppColors.peach,
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    const ProgressScreen(embedded: false),
                              ),
                            ),
                            child: const Text('Open Full Progress Hub'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<_AcademicModel> _loadModel(AppDataProvider data) async {
    final totals = await data.todayStudyTaskTotals();
    final weekMinutes = await data.rollingWeekStudyMinutes();
    final xp = await data.estimateWeeklyXp();
    final progressRows = await data.studyProgressRange(
      DateTime.now().subtract(const Duration(days: 1)),
      DateTime.now(),
    );

    final tasks = <_PlannerTask>[];
    var startHour = 9;
    for (final row in progressRows.take(3)) {
      final subject = (row['subject'] as String? ?? 'Study block').trim();
      final planned = row['planned'] as int? ?? 0;
      final completed = row['completed'] as int? ?? 0;
      final minutes = planned > 0 ? planned * 15 : 45;
      final priority = completed >= planned && planned > 0
          ? 'Done'
          : planned >= 4
          ? 'High'
          : planned >= 2
          ? 'Med'
          : 'Low';
      tasks.add(
        _PlannerTask(
          subject: subject,
          durationMinutes: minutes,
          priority: priority,
          time: '${startHour.toString().padLeft(2, '0')}:00',
          complete: completed >= planned && planned > 0,
        ),
      );
      startHour++;
    }

    if (tasks.isEmpty) {
      tasks.addAll([
        const _PlannerTask(
          subject: 'Math Chapter Review',
          durationMinutes: 45,
          priority: 'High',
          time: '09:00',
        ),
        const _PlannerTask(
          subject: 'History Reading',
          durationMinutes: 30,
          priority: 'Med',
          time: '10:00',
        ),
        const _PlannerTask(
          subject: 'Science Lab Draft',
          durationMinutes: 60,
          priority: 'High',
          time: '11:00',
        ),
      ]);
    }

    return _AcademicModel(
      planned: totals['planned'] ?? 0,
      completed: totals['completed'] ?? 0,
      weekMinutes: weekMinutes,
      xp: xp,
      tasks: tasks,
    );
  }
}

class _AcademicModel {
  const _AcademicModel({
    required this.planned,
    required this.completed,
    required this.weekMinutes,
    required this.xp,
    required this.tasks,
  });

  final int planned;
  final int completed;
  final int weekMinutes;
  final int xp;
  final List<_PlannerTask> tasks;
}

class _PlannerTask {
  const _PlannerTask({
    required this.subject,
    required this.durationMinutes,
    required this.priority,
    required this.time,
    this.complete = false,
  });

  final String subject;
  final int durationMinutes;
  final String priority;
  final String time;
  final bool complete;
}

class _AcademicLoading extends StatelessWidget {
  const _AcademicLoading();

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

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.violet : AppColors.slate,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 3,
              width: selected ? 98 : 42,
              decoration: BoxDecoration(
                color: selected ? AppColors.violet : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TodayPlanCard extends StatelessWidget {
  const _TodayPlanCard({required this.model});

  final _AcademicModel model;

  @override
  Widget build(BuildContext context) {
    final remaining = (model.planned - model.completed).clamp(0, 999);
    final planTitle = model.planned == 0
        ? 'No tasks logged yet'
        : '${model.planned} tasks planned, $remaining remaining';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.violet.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Today\'s Plan',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            planTitle,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppColors.slate),
          ),
          const SizedBox(height: 18),
          Text(
            'Auto-generated timetable',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          ...model.tasks.map(
            (task) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 56,
                    child: Text(
                      task.time,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.slate,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: _priorityBg(task.priority),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${task.time} - ${task.subject} (${task.durationMinutes}m)',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          _PriorityBadge(priority: task.priority),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _priorityBg(String priority) {
    switch (priority) {
      case 'High':
        return const Color(0xFFF7EAF2);
      case 'Med':
        return const Color(0xFFFFF3E2);
      case 'Done':
        return const Color(0xFFEAF8F2);
      default:
        return const Color(0xFFEAF6FB);
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.slate),
        ),
      ],
    );
  }
}

class _StudyTaskTile extends StatelessWidget {
  const _StudyTaskTile({required this.task});

  final _PlannerTask task;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: task.complete ? AppColors.violet : Colors.transparent,
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Icon(
            task.complete
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            color: task.complete
                ? AppColors.violet
                : AppColors.slate.withValues(alpha: 0.7),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.subject,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    decoration: task.complete
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                const SizedBox(height: 6),
                _PriorityBadge(priority: task.priority),
              ],
            ),
          ),
          Text(
            '${task.durationMinutes}m',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _PriorityBadge extends StatelessWidget {
  const _PriorityBadge({required this.priority});

  final String priority;

  @override
  Widget build(BuildContext context) {
    final color = switch (priority) {
      'High' => AppColors.coral,
      'Med' => AppColors.gold,
      'Done' => AppColors.mint,
      _ => AppColors.aqua,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        priority,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _AutoPlannerCard extends StatelessWidget {
  const _AutoPlannerCard({required this.weekMinutes, required this.xp});

  final int weekMinutes;
  final int xp;

  @override
  Widget build(BuildContext context) {
    final suggestion = weekMinutes < 180
        ? 'Try two 25 minute sessions tonight to catch up with your weekly target.'
        : 'You are pacing well. Schedule a short review block before bed to lock in memory.';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF745BF5), Color(0xFF22C7B8)],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                'Smart planner insight',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            suggestion,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.92),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'This week: $weekMinutes focused minutes and $xp XP earned.',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureBlueprintGrid extends StatelessWidget {
  const _FeatureBlueprintGrid();

  @override
  Widget build(BuildContext context) {
    final items = const [
      _FeatureBlueprintItem(
        title: 'GPA Simulator',
        text: 'Model final exam scores and semester standing.',
        icon: Icons.functions_rounded,
        accent: AppColors.violet,
      ),
      _FeatureBlueprintItem(
        title: 'Assignments',
        text: 'Priorities, overdue status, and draft attachments.',
        icon: Icons.assignment_rounded,
        accent: AppColors.peach,
      ),
      _FeatureBlueprintItem(
        title: 'Flashcards',
        text: 'Topic cards with spaced revision windows.',
        icon: Icons.style_rounded,
        accent: AppColors.mint,
      ),
      _FeatureBlueprintItem(
        title: 'Group Rooms',
        text: 'Shared timers and accountability check-ins.',
        icon: Icons.groups_rounded,
        accent: AppColors.aqua,
      ),
      _FeatureBlueprintItem(
        title: 'Wellbeing',
        text: 'Stress, sleep, breaks, water, and balance reports.',
        icon: Icons.spa_rounded,
        accent: AppColors.coral,
      ),
      _FeatureBlueprintItem(
        title: 'AI + Sync',
        text: 'Assistant prompts, offline use, and portal import.',
        icon: Icons.hub_rounded,
        accent: AppColors.gold,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Full study toolkit',
          subtitle: 'Feature areas from the Focus & Progress product spec',
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.92,
          ),
          itemBuilder: (context, index) =>
              _FeatureBlueprintTile(item: items[index]),
        ),
      ],
    );
  }
}

class _FeatureBlueprintItem {
  const _FeatureBlueprintItem({
    required this.title,
    required this.text,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String text;
  final IconData icon;
  final Color accent;
}

class _FeatureBlueprintTile extends StatelessWidget {
  const _FeatureBlueprintTile({required this.item});

  final _FeatureBlueprintItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(22),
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
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(item.icon, color: item.accent),
          ),
          const Spacer(),
          Text(
            item.title,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            item.text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.slate,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickLaunchItem {
  const _QuickLaunchItem({
    required this.title,
    required this.icon,
    required this.accent,
    required this.screen,
  });

  final String title;
  final IconData icon;
  final Color accent;
  final Widget screen;
}

class _QuickLaunchGrid extends StatelessWidget {
  const _QuickLaunchGrid({required this.items});

  final List<_QuickLaunchItem> items;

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
        childAspectRatio: 1.3,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => item.screen)),
          child: Ink(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: item.accent.withValues(alpha: 0.14)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: item.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(item.icon, color: item.accent),
                ),
                const Spacer(),
                Text(
                  item.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MiniStatRow extends StatelessWidget {
  const _MiniStatRow({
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}
