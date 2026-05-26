import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_data_provider.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

Color _parseHex(String hex) {
  try {
    var h = hex.trim();
    if (h.startsWith('#')) h = h.substring(1);
    if (h.length == 6) h = 'FF$h';
    return Color(int.parse(h, radix: 16));
  } catch (_) {
    return const Color(0xFF3B82F6);
  }
}

class TimetableScreen extends StatelessWidget {
  const TimetableScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Timetable')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAdd(context),
        icon: const Icon(Icons.add),
        label: const Text('Add slot'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: data.timetable(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final rows = snap.data!;
          if (rows.isEmpty) {
            return const Center(child: Text('No sessions yet. Add your first block.'));
          }
          final byDay = <int, List<Map<String, dynamic>>>{};
          for (final r in rows) {
            final d = r['day_of_week'] as int;
            byDay.putIfAbsent(d, () => []).add(r);
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: 7,
            itemBuilder: (context, day) {
              final list = byDay[day] ?? [];
              if (list.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, top: 12),
                    child: Text(
                      _days[day],
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  ...list.map((r) {
                    final color = _parseHex(r['color_hex'] as String? ?? '#3B82F6');
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(backgroundColor: color.withValues(alpha: 0.3)),
                        title: Text(r['subject'] as String),
                        subtitle: Text(
                          '${r['start_time']} – ${r['end_time']}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            await data.deleteTimetableEntry(r['id'] as int);
                          },
                        ),
                      ),
                    );
                  }),
                ],
              );
            },
          );
        },
      ),
    );
  }

  static Future<void> _openAdd(BuildContext context) async {
    final subject = TextEditingController();
    int day = 0;
    TimeOfDay start = const TimeOfDay(hour: 9, minute: 0);
    TimeOfDay end = const TimeOfDay(hour: 10, minute: 0);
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
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('New slot', style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  TextField(
                    controller: subject,
                    decoration: const InputDecoration(labelText: 'Subject'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: day,
                    items: List.generate(
                      7,
                      (i) => DropdownMenuItem(value: i, child: Text(_days[i])),
                    ),
                    onChanged: (v) => setS(() => day = v ?? 0),
                    decoration: const InputDecoration(labelText: 'Day'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final t = await showTimePicker(
                              context: ctx,
                              initialTime: start,
                            );
                            if (t != null) setS(() => start = t);
                          },
                          child: Text('Start ${start.format(ctx)}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final t = await showTimePicker(
                              context: ctx,
                              initialTime: end,
                            );
                            if (t != null) setS(() => end = t);
                          },
                          child: Text('End ${end.format(ctx)}'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () async {
                      if (subject.text.trim().isEmpty) return;
                      await data.addTimetableEntry(
                        subject: subject.text.trim(),
                        dayOfWeek: day,
                        start:
                            '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}',
                        end:
                            '${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}',
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Save'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
