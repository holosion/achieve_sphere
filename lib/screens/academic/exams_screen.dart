import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_data_provider.dart';

class ExamsScreen extends StatefulWidget {
  const ExamsScreen({super.key});

  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsScreenState extends State<ExamsScreen> {
  final _unit = TextEditingController();
  final _score = TextEditingController();
  final _max = TextEditingController(text: '100');
  int _refresh = 0;
  int? _semesterId;

  @override
  void dispose() {
    _unit.dispose();
    _score.dispose();
    _max.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Exams & analytics')),
      body: RefreshIndicator(
        onRefresh: () async => setState(() => _refresh++),
        child: FutureBuilder<Map<String, dynamic>>(
          key: ValueKey(_refresh),
          future: _examsAndSemesters(data),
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
            final exams = snap.data!['exams'] as List<Map<String, dynamic>>;
            final semesters = snap.data!['semesters'] as List<Map<String, dynamic>>;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Text('Add result', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                TextField(
                  controller: _unit,
                  decoration: const InputDecoration(labelText: 'Course / unit'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _score,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Score'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _max,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Max'),
                      ),
                    ),
                  ],
                ),
                if (semesters.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    initialValue: _semesterId,
                    decoration: const InputDecoration(labelText: 'Semester (optional)'),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('Not linked')),
                      ...semesters.map(
                        (s) => DropdownMenuItem<int?>(
                          value: s['id'] as int,
                          child: Text(s['name'] as String),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _semesterId = v),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    final s = double.tryParse(_score.text);
                    final m = double.tryParse(_max.text);
                    if (_unit.text.trim().isEmpty || s == null || m == null || m <= 0) {
                      return;
                    }
                    await data.addExam(
                      unit: _unit.text.trim(),
                      score: s,
                      maxScore: m,
                      semesterId: _semesterId,
                    );
                    setState(() => _refresh++);
                  },
                  child: const Text('Save exam'),
                ),
                const SizedBox(height: 28),
                if (exams.isNotEmpty) ...[
                  Text('Recent scores (%)', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 220,
                    child: _ExamBars(exams.take(8).toList().reversed.toList()),
                  ),
                ],
                const SizedBox(height: 24),
                Text('Effort vs results', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                FutureBuilder<Map<String, dynamic>>(
                  future: _correlationData(data),
                  builder: (context, cSnap) {
                    if (!cSnap.hasData) {
                      return const LinearProgressIndicator();
                    }
                    final c = cSnap.data!;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Avg exam % (last 30d): ${c['avgExam']}',
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Study minutes (last 7d): ${c['studyMin']}',
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              c['hint'] as String,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
                Text('All exams', style: Theme.of(context).textTheme.titleMedium),
                ...exams.map((e) {
                  final pct = ((e['score'] as num) / (e['max_score'] as num) * 100)
                      .clamp(0, 100)
                      .toStringAsFixed(1);
                  return Card(
                    child: ListTile(
                      title: Text(e['unit'] as String),
                      subtitle: Text(e['exam_date'] as String? ?? ''),
                      trailing: Text('$pct%'),
                    ),
                  );
                }),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<Map<String, dynamic>> _examsAndSemesters(AppDataProvider data) async {
    final exams = await data.exams();
    final semesters = await data.semesters();
    return {'exams': exams, 'semesters': semesters};
  }

  Future<Map<String, dynamic>> _correlationData(AppDataProvider data) async {
    final from = DateTime.now().subtract(const Duration(days: 30));
    final exams = await data.exams();
    double sum = 0, w = 0;
    for (final e in exams) {
      final d = e['exam_date'] as String?;
      if (d == null) continue;
      try {
        final dt = DateTime.parse(d);
        if (dt.isAfter(from)) {
          final pct = (e['score'] as num) / (e['max_score'] as num);
          sum += pct;
          w += 1;
        }
      } catch (_) {}
    }
    final avgExam = w == 0 ? 0.0 : (sum / w * 100);
    final sessions = await data.studySessionsSince(
      DateTime.now().subtract(const Duration(days: 7)),
    );
    var sec = 0;
    for (final s in sessions) {
      sec += s['duration_seconds'] as int? ?? 0;
    }
    final studyMin = sec ~/ 60;
    String hint;
    if (studyMin < 60 && avgExam < 70) {
      hint = 'Try increasing focused study time alongside assessments.';
    } else if (studyMin > 120 && avgExam >= 75) {
      hint = 'Strong link between effort and outcomes — keep the rhythm.';
    } else {
      hint = 'Track both timer sessions and grades to spot your personal trend.';
    }
    return {
      'avgExam': avgExam.toStringAsFixed(1),
      'studyMin': studyMin,
      'hint': hint,
    };
  }
}

class _ExamBars extends StatelessWidget {
  const _ExamBars(this.exams);
  final List<Map<String, dynamic>> exams;

  @override
  Widget build(BuildContext context) {
    return BarChart(
      BarChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, m) {
                final i = v.toInt();
                if (i < 0 || i >= exams.length) return const SizedBox.shrink();
                final u = exams[i]['unit'] as String;
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    u.length > 6 ? '${u.substring(0, 6)}…' : u,
                    style: const TextStyle(fontSize: 9),
                  ),
                );
              },
            ),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 28),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        barGroups: List.generate(exams.length, (i) {
          final e = exams[i];
          final pct = ((e['score'] as num) / (e['max_score'] as num) * 100).clamp(0, 100).toDouble();
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: pct,
                width: 16,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                color: Theme.of(context).colorScheme.primary,
              ),
            ],
          );
        }),
      ),
    );
  }
}
