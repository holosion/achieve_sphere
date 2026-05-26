import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../auth/login_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _goalCtrl = TextEditingController();
  int _studyH = 18;
  int _studyM = 0;
  int _fitH = 8;
  int _fitM = 0;
  bool _loadedPrefs = false;

  @override
  void dispose() {
    _goalCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs(AuthProvider auth) async {
    final prefs = await SharedPreferences.getInstance();
    final goal = await auth.getCalorieGoal();
    _goalCtrl.text = '${goal ?? 2000}';
    _studyH = prefs.getInt('rem_study_h') ?? 18;
    _studyM = prefs.getInt('rem_study_m') ?? 0;
    _fitH = prefs.getInt('rem_fit_h') ?? 8;
    _fitM = prefs.getInt('rem_fit_m') ?? 0;
    setState(() => _loadedPrefs = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final auth = context.watch<AuthProvider>();
    final data = context.watch<AppDataProvider>();
    final name = (auth.email ?? 'alex@study.app').split('@').first;

    if (!_loadedPrefs && auth.isLoggedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadPrefs(auth));
    }

    return Container(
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
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 140),
          children: [
            Text(
              'Profile',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                children: [
                  Container(
                    height: 92,
                    width: 92,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [AppColors.violet, AppColors.mint],
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      name.isEmpty ? 'A' : name[0].toUpperCase(),
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _prettyName(name),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    auth.email ?? '',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.slate,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Preferences',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
            ),
            const SizedBox(height: 12),
            _SettingsCard(
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Dark mode'),
                    subtitle: const Text('Switch the overall appearance'),
                    value: theme.isDark,
                    onChanged: (_) => theme.toggle(),
                  ),
                  const Divider(),
                  TextField(
                    controller: _goalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Daily calorie goal',
                      suffixText: 'kcal',
                    ),
                  ),
                  const SizedBox(height: 12),
                  _TimeTile(
                    title: 'Study reminder',
                    value: _timeLabel(_studyH, _studyM),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(hour: _studyH, minute: _studyM),
                      );
                      if (picked != null) {
                        setState(() {
                          _studyH = picked.hour;
                          _studyM = picked.minute;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  _TimeTile(
                    title: 'Fitness reminder',
                    value: _timeLabel(_fitH, _fitM),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(hour: _fitH, minute: _fitM),
                      );
                      if (picked != null) {
                        setState(() {
                          _fitH = picked.hour;
                          _fitM = picked.minute;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        final goal = int.tryParse(_goalCtrl.text);
                        if (goal != null) await auth.setCalorieGoal(goal);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setInt('rem_study_h', _studyH);
                        await prefs.setInt('rem_study_m', _studyM);
                        await prefs.setInt('rem_fit_h', _fitH);
                        await prefs.setInt('rem_fit_m', _fitM);
                        await NotificationService.requestAndroidPermission();
                        await NotificationService.scheduleDailyReminders(
                          studyHour: _studyH,
                          studyMinute: _studyM,
                          fitnessHour: _fitH,
                          fitnessMinute: _fitM,
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Profile settings updated.')),
                        );
                      },
                      child: const Text('Save Preferences'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Goals',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: data.goals(),
              builder: (context, snap) {
                final goals = snap.data ?? [];
                return _SettingsCard(
                  child: Column(
                    children: [
                      ...goals.map(
                        (goal) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${goal['category']} - ${goal['period']}'),
                          subtitle: Text('${goal['target']} ${goal['metric']}'),
                          trailing: IconButton(
                            onPressed: () async {
                              await data.deleteGoal(goal['id'] as int);
                              if (!context.mounted) return;
                              setState(() {});
                            },
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          height: 40,
                          width: 40,
                          decoration: BoxDecoration(
                            color: AppColors.violet.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.add_rounded, color: AppColors.violet),
                        ),
                        title: const Text('Add a new goal'),
                        subtitle: const Text('Study or fitness targets'),
                        onTap: () => _addGoalDialog(context, data),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            _SettingsCard(
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.lock_outline_rounded),
                    title: const Text('Offline-first data'),
                    subtitle: const Text('Your progress stays on this device for now.'),
                  ),
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.logout_rounded),
                    title: const Text('Log out'),
                    onTap: () async {
                      await auth.logout();
                      if (!context.mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
                        (route) => false,
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addGoalDialog(BuildContext context, AppDataProvider data) async {
    final category = TextEditingController(text: 'study');
    final target = TextEditingController(text: '60');
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        var period = 'daily';
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('New goal'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: category,
                    decoration: const InputDecoration(labelText: 'Category'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: target,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Target'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: period,
                    items: const [
                      DropdownMenuItem(value: 'daily', child: Text('Daily')),
                      DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
                    ],
                    onChanged: (value) {
                      setDialogState(() => period = value ?? 'daily');
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    final parsed = double.tryParse(target.text);
                    if (parsed == null) return;
                    await data.addGoal(
                      category: category.text.trim().isEmpty ? 'general' : category.text.trim(),
                      period: period,
                      target: parsed,
                      metric: category.text.toLowerCase().contains('fit')
                          ? 'active minutes'
                          : 'study minutes',
                    );
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    setState(() {});
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  static String _timeLabel(int hour, int minute) {
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  static String _prettyName(String raw) {
    if (raw.isEmpty) return 'Alex';
    return raw[0].toUpperCase() + raw.substring(1);
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(24),
      ),
      child: child,
    );
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.title,
    required this.value,
    required this.onTap,
  });

  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.mist,
          borderRadius: BorderRadius.circular(18),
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
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.slate,
                        ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.schedule_rounded),
          ],
        ),
      ),
    );
  }
}
