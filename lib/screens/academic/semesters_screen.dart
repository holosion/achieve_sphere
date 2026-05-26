import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_data_provider.dart';

class SemestersScreen extends StatefulWidget {
  const SemestersScreen({super.key});

  @override
  State<SemestersScreen> createState() => _SemestersScreenState();
}

class _SemestersScreenState extends State<SemestersScreen> {
  int _refresh = 0;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Semesters')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addSemester(context),
        icon: const Icon(Icons.add),
        label: const Text('Semester'),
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
            final semesters = snap.data!['semesters'] as List<Map<String, dynamic>>;
            final stats = snap.data!['stats'] as Map<int, Map<String, dynamic>>;
            if (semesters.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  Center(
                    child: Text(
                      'Add a semester to organize grades and progress.',
                    ),
                  ),
                ],
              );
            }
            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: semesters.length,
              itemBuilder: (context, i) {
                final s = semesters[i];
                final id = s['id'] as int;
                final st = stats[id]!;
                final avg = st['avg'] as double;
                final weak = st['weak'] as String?;
                final strong = st['strong'] as String?;
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                s['name'] as String,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await data.deleteSemester(id);
                                setState(() => _refresh++);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('Average exam %: ${avg.toStringAsFixed(1)}'),
                        if (strong != null) Text('Strong: $strong'),
                        if (weak != null) Text('Needs work: $weak'),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 100,
                          child: _MiniTrend(st['trend'] as List<double>),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<Map<String, dynamic>> _load(AppDataProvider data) async {
    final semesters = await data.semesters();
    final stats = <int, Map<String, dynamic>>{};
    for (final s in semesters) {
      final id = s['id'] as int;
      final exams = await data.exams(semesterId: id);
      double sum = 0, n = 0;
      for (final e in exams) {
        final pct = (e['score'] as num) / (e['max_score'] as num) * 100;
        sum += pct;
        n += 1;
      }
      final avg = n == 0 ? 0.0 : sum / n;
      String? weak;
      String? strong;
      if (exams.isNotEmpty) {
        Map<String, double>? best, worst;
        for (final e in exams) {
          final u = e['unit'] as String;
          final pct = (e['score'] as num) / (e['max_score'] as num) * 100;
          best ??= {u: pct};
          worst ??= {u: pct};
          if (pct > best.values.first) best = {u: pct};
          if (pct < worst.values.first) worst = {u: pct};
        }
        strong = best?.keys.first;
        weak = worst?.keys.first;
      }
      final progress = await data.studyProgressRange(
        DateTime.now().subtract(const Duration(days: 30)),
        DateTime.now(),
      );
      final trend = <double>[];
      for (var w = 3; w >= 0; w--) {
        final from = DateTime.now().subtract(Duration(days: (w + 1) * 7));
        final to = DateTime.now().subtract(Duration(days: w * 7));
        var c = 0, p = 0;
        for (final row in progress) {
          final d = DateTime.tryParse(row['date'] as String);
          if (d != null && !d.isBefore(from) && d.isBefore(to)) {
            c += row['completed'] as int? ?? 0;
            p += row['planned'] as int? ?? 0;
          }
        }
        trend.add(p == 0 ? 0 : c / p * 100);
      }
      stats[id] = {
        'avg': avg,
        'weak': weak,
        'strong': strong,
        'trend': trend,
      };
    }
    return {'semesters': semesters, 'stats': stats};
  }

  Future<void> _addSemester(BuildContext context) async {
    final name = TextEditingController();
    final data = context.read<AppDataProvider>();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New semester'),
        content: TextField(
          controller: name,
          decoration: const InputDecoration(labelText: 'Name (e.g. Fall 2026)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (name.text.trim().isEmpty) return;
              await data.addSemester(name.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
              setState(() => _refresh++);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _MiniTrend extends StatelessWidget {
  const _MiniTrend(this.values);
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    if (values.every((e) => e == 0)) {
      return Center(
        child: Text(
          'No weekly task ratio yet',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: List.generate(
              values.length,
              (i) => FlSpot(i.toDouble(), values[i].clamp(0, 100)),
            ),
            isCurved: true,
            color: Theme.of(context).colorScheme.tertiary,
            barWidth: 2,
            dotData: const FlDotData(show: true),
          ),
        ],
      ),
    );
  }
}
