import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/app_data_provider.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({
    super.key,
    this.embedded = false,
  });

  final bool embedded;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  final _subject = TextEditingController();
  final _planned = TextEditingController(text: '3');
  final _completed = TextEditingController(text: '1');
  int _refresh = 0;

  @override
  void dispose() {
    _subject.dispose();
    _planned.dispose();
    _completed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final content = Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFF9FBFF),
            Color(0xFFF7F2FF),
            Color(0xFFF4FCFA),
          ],
        ),
      ),
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => setState(() => _refresh++),
          child: FutureBuilder<List<Map<String, dynamic>>>(
            key: ValueKey(_refresh),
            future: data.studyProgressRange(
              DateTime.now().subtract(const Duration(days: 20)),
              DateTime.now(),
            ),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const _ProgressLoading();
              }

              final rows = snap.data!;
              var planned = 0;
              var completed = 0;
              final byDay = <String, int>{};
              for (final row in rows) {
                planned += row['planned'] as int? ?? 0;
                completed += row['completed'] as int? ?? 0;
                final date = row['date'] as String;
                byDay[date] = (byDay[date] ?? 0) + (row['completed'] as int? ?? 0);
              }

              final ratio =
                  planned == 0 ? 0.0 : (completed / planned).clamp(0.0, 1.0).toDouble();
              final stage = ratio < 0.25
                  ? 1
                  : ratio < 0.5
                      ? 2
                      : ratio < 0.75
                          ? 3
                          : 4;
              final level = ((completed * 65) / 320).floor() + 1;
              final xp = completed * 65 + planned * 20;
              final nextXp = level * 320;

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 140),
                children: [
                  Text(
                    'Your Progress',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: 18),
                  _EvolutionCard(
                    stage: stage,
                    ratio: ratio,
                    level: level,
                    xp: xp,
                    nextXp: nextXp,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Achievements',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _AchievementTile(
                          title: 'Study Star',
                          subtitle: 'Complete 50 tasks',
                          unlocked: completed >= 50,
                          icon: Icons.star_rounded,
                          color: AppColors.violet,
                        ),
                        const SizedBox(width: 12),
                        _AchievementTile(
                          title: 'Steps Master',
                          subtitle: 'Build study + move discipline',
                          unlocked: completed >= 20,
                          icon: Icons.directions_walk_rounded,
                          color: AppColors.mint,
                        ),
                        const SizedBox(width: 12),
                        _AchievementTile(
                          title: 'Weekly Hero',
                          subtitle: 'Hit 75% completion',
                          unlocked: ratio >= 0.75,
                          icon: Icons.emoji_events_rounded,
                          color: AppColors.gold,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Weekly Summary',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: 12),
                  _HeatmapCard(byDay: byDay),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 230,
                    child: _TrendChart(byDay: byDay),
                  ),
                  const SizedBox(height: 18),
                  _QuickLogCard(
                    subject: _subject,
                    planned: _planned,
                    completed: _completed,
                    onSave: () async {
                      if (_subject.text.trim().isEmpty) return;
                      await data.upsertStudyProgress(
                        date: today,
                        subject: _subject.text.trim(),
                        planned: int.tryParse(_planned.text) ?? 0,
                        completed: int.tryParse(_completed.text) ?? 0,
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Today\'s study progress was saved.')),
                      );
                      setState(() => _refresh++);
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    if (widget.embedded) return content;
    return Scaffold(body: content);
  }
}

class _ProgressLoading extends StatelessWidget {
  const _ProgressLoading();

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

class _EvolutionCard extends StatelessWidget {
  const _EvolutionCard({
    required this.stage,
    required this.ratio,
    required this.level,
    required this.xp,
    required this.nextXp,
  });

  final int stage;
  final double ratio;
  final int level;
  final int xp;
  final int nextXp;

  @override
  Widget build(BuildContext context) {
    final foxes = ['🦊', '🦊📘', '🦊🎓', '🦊👑'];
    final names = ['Cub', 'Explorer', 'Scholar', 'Master'];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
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
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(4, (index) {
              final active = index < stage;
              return Expanded(
                child: Column(
                  children: [
                    Text(
                      foxes[index],
                      style: TextStyle(fontSize: active ? 34 : 28),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Stage ${index + 1}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    Text(
                      names[index],
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.slate,
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            }),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 10,
              backgroundColor: const Color(0xFFE7EAF2),
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.violet),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                'Level $level',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const Spacer(),
              Text(
                '${(ratio * 100).round()}%',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.mint,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '$xp/$nextXp XP',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.slate,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({
    required this.title,
    required this.subtitle,
    required this.unlocked,
    required this.icon,
    required this.color,
  });

  final String title;
  final String subtitle;
  final bool unlocked;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final activeColor = unlocked ? color : AppColors.slate.withValues(alpha: 0.18);
    return Container(
      width: 140,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Container(
            height: 58,
            width: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  activeColor.withValues(alpha: 0.22),
                  activeColor.withValues(alpha: 0.08),
                ],
              ),
            ),
            child: Icon(icon, color: unlocked ? color : AppColors.slate),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.slate,
                ),
          ),
        ],
      ),
    );
  }
}

class _HeatmapCard extends StatelessWidget {
  const _HeatmapCard({required this.byDay});

  final Map<String, int> byDay;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = List.generate(
      7,
      (index) => now.subtract(Duration(days: 6 - index)),
    );

    Color colorForValue(int value) {
      if (value <= 0) return const Color(0xFFE7EBF3);
      if (value < 2) return const Color(0xFFC7F1E7);
      if (value < 4) return const Color(0xFF80DEC7);
      return AppColors.mint;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Oct-style heatmap',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const Spacer(),
              Text(
                DateFormat('MMM d').format(days.first),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.slate,
                    ),
              ),
              Text(
                ' - ${DateFormat('MMM d').format(days.last)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.slate,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: days.map((day) {
              final key = DateFormat('yyyy-MM-dd').format(day);
              final value = byDay[key] ?? 0;
              return Column(
                children: [
                  Text(
                    DateFormat('E').format(day),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.slate,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    direction: Axis.vertical,
                    spacing: 4,
                    children: List.generate(
                      4,
                      (index) => Container(
                        height: 12,
                        width: 18,
                        decoration: BoxDecoration(
                          color: index < value.clamp(0, 4)
                              ? colorForValue(value)
                              : const Color(0xFFE7EBF3),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.byDay});

  final Map<String, int> byDay;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final keys = List.generate(
      7,
      (index) => DateFormat('yyyy-MM-dd').format(now.subtract(Duration(days: 6 - index))),
    );
    final spots = <FlSpot>[];
    for (var i = 0; i < keys.length; i++) {
      spots.add(FlSpot(i.toDouble(), (byDay[keys[i]] ?? 0).toDouble()));
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(24),
      ),
      child: LineChart(
        LineChartData(
          minY: 0,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: AppColors.slate.withValues(alpha: 0.10),
              strokeWidth: 1,
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, _) => Text(
                  value.toInt().toString(),
                  style: const TextStyle(fontSize: 11, color: AppColors.slate),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, _) {
                  final index = value.round();
                  if (index < 0 || index >= keys.length) {
                    return const SizedBox.shrink();
                  }
                  final parts = keys[index].split('-');
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${parts[1]}/${parts[2]}',
                      style: const TextStyle(fontSize: 11, color: AppColors.slate),
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: AppColors.aqua,
              barWidth: 3.5,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
                  radius: 4,
                  color: AppColors.violet,
                  strokeColor: Colors.white,
                  strokeWidth: 2,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.aqua.withValues(alpha: 0.28),
                    AppColors.aqua.withValues(alpha: 0.02),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickLogCard extends StatelessWidget {
  const _QuickLogCard({
    required this.subject,
    required this.planned,
    required this.completed,
    required this.onSave,
  });

  final TextEditingController subject;
  final TextEditingController planned;
  final TextEditingController completed;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick planner update',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Add a subject and track today\'s completed tasks in one place.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.slate,
                ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: subject,
            decoration: const InputDecoration(labelText: 'Task or subject'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: planned,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Planned'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: completed,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Completed'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onSave,
              child: const Text('Save Today\'s Progress'),
            ),
          ),
        ],
      ),
    );
  }
}
