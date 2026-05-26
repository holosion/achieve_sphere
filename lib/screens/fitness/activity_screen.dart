import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../providers/app_data_provider.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  int _refresh = 0;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Activities')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _logSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Log'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => setState(() => _refresh++),
        child: FutureBuilder<Map<String, dynamic>>(
          key: ValueKey(_refresh),
          future: _load(data),
          builder: (context, snap) {
            if (!snap.hasData) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 80),
                  Center(child: CircularProgressIndicator()),
                ],
              );
            }
            final today = snap.data!['today'] as Map<String, dynamic>;
            final week = snap.data!['weekKm'] as List<double>;
            final weekLabels = snap.data!['weekLabels'] as List<String>;
            final logs = snap.data!['logs'] as List<Map<String, dynamic>>;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Text('Today', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _MiniStat(
                        label: 'Steps',
                        value: '${today['steps']}',
                      ),
                    ),
                    Expanded(
                      child: _MiniStat(
                        label: 'Distance',
                        value: '${(today['dist'] as double).toStringAsFixed(2)} km',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text('Weekly distance (km)', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                SizedBox(
                  height: 200,
                  child: BarChart(
                    BarChartData(
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (v, m) {
                              final i = v.toInt();
                              if (i < 0 || i >= weekLabels.length) {
                                return const SizedBox.shrink();
                              }
                              return Text(weekLabels[i], style: const TextStyle(fontSize: 10));
                            },
                          ),
                        ),
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: true, reservedSize: 32),
                        ),
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      ),
                      barGroups: List.generate(
                        7,
                        (i) => BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: week[i],
                              width: 14,
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                              color: Theme.of(context).colorScheme.secondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Recent logs', style: Theme.of(context).textTheme.titleMedium),
                ...logs.map(
                  (l) => Card(
                    child: ListTile(
                      leading: Icon(_iconFor(l['activity_type'] as String)),
                      title: Text(l['name'] as String? ?? l['activity_type'] as String),
                      subtitle: Text(l['logged_date'] as String),
                      trailing: Text(
                        '${(l['distance_km'] as num?)?.toStringAsFixed(1) ?? '0'} km · ${l['duration_minutes']}m',
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  IconData _iconFor(String t) {
    switch (t) {
      case 'run':
        return Icons.directions_run;
      case 'cycle':
        return Icons.directions_bike;
      case 'workout':
        return Icons.fitness_center;
      default:
        return Icons.directions_walk;
    }
  }

  Future<Map<String, dynamic>> _load(AppDataProvider data) async {
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final stepRow = await data.todaySteps();
    final steps = stepRow?['steps'] as int? ?? 0;
    final distSteps = (stepRow?['distance_km'] as num?)?.toDouble() ?? 0;
    final distFit = await data.totalDistanceKmDay(todayStr);
    final weekKm = <double>[];
    for (var i = 6; i >= 0; i--) {
      final d = now.subtract(Duration(days: i));
      final ds = DateFormat('yyyy-MM-dd').format(d);
      final row = await data.dailyStepsFor(ds);
      final fromSteps = (row?['distance_km'] as num?)?.toDouble() ?? 0;
      final fromFit = await data.totalDistanceKmDay(ds);
      weekKm.add(fromSteps + fromFit);
    }
    final logs = await data.fitnessLogsSince(now.subtract(const Duration(days: 14)));
    final weekLabels = List.generate(
      7,
      (i) => DateFormat('EEE').format(now.subtract(Duration(days: 6 - i))),
    );
    return {
      'today': {'steps': steps, 'dist': distSteps + distFit},
      'weekKm': weekKm,
      'weekLabels': weekLabels,
      'logs': logs,
    };
  }

  Future<void> _logSheet(BuildContext context) async {
    String type = 'walk';
    final name = TextEditingController();
    final dist = TextEditingController();
    final dur = TextEditingController(text: '15');
    final reps = TextEditingController();
    final data = context.read<AppDataProvider>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: StatefulBuilder(
            builder: (ctx, setS) {
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Log activity', style: Theme.of(ctx).textTheme.titleLarge),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: type,
                      items: const [
                        DropdownMenuItem(value: 'walk', child: Text('Walk')),
                        DropdownMenuItem(value: 'run', child: Text('Run')),
                        DropdownMenuItem(value: 'cycle', child: Text('Cycle')),
                        DropdownMenuItem(value: 'workout', child: Text('Workout')),
                      ],
                      onChanged: (v) => setS(() => type = v ?? 'walk'),
                      decoration: const InputDecoration(labelText: 'Type'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Label (optional)'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: dist,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Distance km'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: dur,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Minutes'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: reps,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Reps (workout)'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () async {
                        await data.logFitness(
                          activityType: type,
                          distanceKm: double.tryParse(dist.text) ?? 0,
                          durationMinutes: int.tryParse(dur.text) ?? 0,
                          reps: int.tryParse(reps.text),
                          name: name.text.trim().isEmpty ? null : name.text.trim(),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        setState(() => _refresh++);
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            Text(value, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}
