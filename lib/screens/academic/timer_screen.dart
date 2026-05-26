import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/services/focus_mode_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_data_provider.dart';

enum _FocusPhase { focus, breakTime }

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> with WidgetsBindingObserver {
  final _subject = TextEditingController(text: 'Course reading');
  Timer? _ticker;
  DateTime? _startedAt;
  Duration _phaseDuration = const Duration(minutes: 45);
  Duration _remaining = const Duration(minutes: 45);
  _FocusPhase _phase = _FocusPhase.focus;
  int _focusMinutes = 45;
  int _breakMinutes = 10;
  int _distractions = 0;
  int _refresh = 0;
  bool _running = false;
  bool _dndActive = false;
  bool _policyAccess = false;
  bool _checkingPolicy = true;
  bool _wentAway = false;
  String _preset = '45/10';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_checkPolicyAccess());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    if (_dndActive) {
      unawaited(FocusModeService.restoreNotifications());
    }
    _subject.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_running) return;
    if (state == AppLifecycleState.resumed) {
      if (_wentAway) {
        setState(() {
          _wentAway = false;
          _distractions++;
        });
      }
      return;
    }
    _wentAway = true;
  }

  Future<void> _checkPolicyAccess() async {
    final access = await FocusModeService.hasNotificationPolicyAccess();
    if (!mounted) return;
    setState(() {
      _policyAccess = access;
      _checkingPolicy = false;
    });
  }

  void _setPreset(String label, int focusMinutes, int breakMinutes) {
    if (_running) return;
    setState(() {
      _preset = label;
      _focusMinutes = focusMinutes;
      _breakMinutes = breakMinutes;
      _phase = _FocusPhase.focus;
      _phaseDuration = Duration(minutes: focusMinutes);
      _remaining = _phaseDuration;
      _startedAt = null;
      _distractions = 0;
    });
  }

  void _adjustFocus(int delta) {
    if (_running) return;
    final next = (_focusMinutes + delta).clamp(5, 180).toInt();
    _setPreset('Custom', next, _breakMinutes);
  }

  void _adjustBreak(int delta) {
    if (_running) return;
    final next = (_breakMinutes + delta).clamp(0, 60).toInt();
    _setPreset('Custom', _focusMinutes, next);
  }

  Future<void> _prepareDoNotDisturb() async {
    final hasAccess = await FocusModeService.hasNotificationPolicyAccess();
    if (!mounted) return;

    if (!hasAccess) {
      final openSettings = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Enable Focus DND'),
          content: const Text(
            'Allow AchieveSphere to use Do Not Disturb so study sessions can silence notifications while calls remain available.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
      if (openSettings == true) {
        await FocusModeService.requestNotificationPolicyAccess();
      }
      if (!mounted) return;
      final refreshed = await FocusModeService.hasNotificationPolicyAccess();
      if (!mounted) return;
      setState(() => _policyAccess = refreshed);
    } else {
      setState(() => _policyAccess = true);
    }

    if (_policyAccess && !_dndActive) {
      final enabled = await FocusModeService.enableDoNotDisturb();
      if (!mounted) return;
      setState(() => _dndActive = enabled);
    }
  }

  Future<void> _start() async {
    if (_running) return;
    if (_phase == _FocusPhase.focus) {
      await _prepareDoNotDisturb();
    }
    if (!mounted) return;
    setState(() {
      _running = true;
      _startedAt ??= DateTime.now();
      _ticker?.cancel();
      _ticker = Timer.periodic(const Duration(seconds: 1), _tick);
    });
  }

  void _pause() {
    _ticker?.cancel();
    setState(() => _running = false);
  }

  void _tick(Timer timer) {
    if (_remaining.inSeconds <= 1) {
      timer.cancel();
      setState(() {
        _remaining = Duration.zero;
        _running = false;
      });
      unawaited(_completePhase());
      return;
    }
    setState(() {
      _remaining -= const Duration(seconds: 1);
    });
  }

  Future<void> _completePhase() async {
    if (_phase == _FocusPhase.focus) {
      await _logFocusSeconds(_phaseDuration.inSeconds);
      await _restoreDnd();
      if (!mounted) return;
      if (_breakMinutes > 0) {
        setState(() {
          _phase = _FocusPhase.breakTime;
          _phaseDuration = Duration(minutes: _breakMinutes);
          _remaining = _phaseDuration;
          _startedAt = null;
          _refresh++;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Focus logged. ${_breakMinutes}m break is ready.'),
          ),
        );
      } else {
        _resetSession(showMessage: true);
      }
      return;
    }

    if (!mounted) return;
    setState(() {
      _phase = _FocusPhase.focus;
      _phaseDuration = Duration(minutes: _focusMinutes);
      _remaining = _phaseDuration;
      _startedAt = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Break complete. Your next focus block is ready.'),
      ),
    );
  }

  Future<void> _stopAndLog() async {
    _ticker?.cancel();
    final elapsedSeconds = math.max(
      0,
      _phaseDuration.inSeconds - _remaining.inSeconds,
    );

    if (_phase == _FocusPhase.focus && elapsedSeconds >= 10) {
      await _logFocusSeconds(elapsedSeconds);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Logged ${_formatShort(Duration(seconds: elapsedSeconds))}.',
          ),
        ),
      );
    } else if (_phase == _FocusPhase.focus && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Study at least 10 seconds to log.')),
      );
    }

    await _restoreDnd();
    if (!mounted) return;
    _resetSession();
  }

  Future<void> _logFocusSeconds(int seconds) async {
    final data = context.read<AppDataProvider>();
    await data.logStudySession(
      durationSeconds: seconds,
      subject: _subject.text.trim().isEmpty ? null : _subject.text.trim(),
      started:
          _startedAt ?? DateTime.now().subtract(Duration(seconds: seconds)),
    );
  }

  Future<void> _restoreDnd() async {
    if (!_dndActive) return;
    await FocusModeService.restoreNotifications();
    if (!mounted) return;
    setState(() => _dndActive = false);
  }

  void _resetSession({bool showMessage = false}) {
    _ticker?.cancel();
    setState(() {
      _running = false;
      _phase = _FocusPhase.focus;
      _phaseDuration = Duration(minutes: _focusMinutes);
      _remaining = _phaseDuration;
      _startedAt = null;
      _distractions = 0;
      _refresh++;
    });
    if (showMessage && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Focus session logged.')));
    }
  }

  String _format(Duration value) {
    final hours = value.inHours;
    final minutes = value.inMinutes.remainder(60);
    final seconds = value.inSeconds.remainder(60);
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String _formatShort(Duration value) {
    final minutes = value.inMinutes;
    final seconds = value.inSeconds.remainder(60);
    if (minutes == 0) return '${seconds}s';
    if (seconds == 0) return '${minutes}m';
    return '${minutes}m ${seconds}s';
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final progress = _phaseDuration.inSeconds == 0
        ? 0.0
        : 1 - (_remaining.inSeconds / _phaseDuration.inSeconds);
    final score = (100 - (_distractions * 12)).clamp(0, 100);
    final phaseLabel = _phase == _FocusPhase.focus ? 'Focus' : 'Break';

    return PopScope(
      onPopInvokedWithResult: (_, _) {
        if (_dndActive) {
          unawaited(FocusModeService.restoreNotifications());
        }
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF12172C), Color(0xFF24324B), Color(0xFF0D6B66)],
            ),
          ),
          child: SafeArea(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                Row(
                  children: [
                    IconButton.filledTonal(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Focus Mode',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                            ),
                      ),
                    ),
                    _DndPill(
                      label: _checkingPolicy
                          ? 'Checking'
                          : _dndActive
                          ? 'DND Live'
                          : _policyAccess
                          ? 'DND Ready'
                          : 'DND Setup',
                      active: _dndActive,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _SubjectCard(
                  subject: _subject,
                  running: _running,
                  dndActive: _dndActive,
                  score: score,
                  distractions: _distractions,
                  onDistraction: _running
                      ? () => setState(() => _distractions++)
                      : null,
                ),
                const SizedBox(height: 18),
                _TimerCard(
                  phaseLabel: phaseLabel,
                  remaining: _format(_remaining),
                  progress: progress.clamp(0.0, 1.0),
                  running: _running,
                  phase: _phase,
                  onStartPause: _running ? _pause : _start,
                  onStop: _remaining == _phaseDuration ? null : _stopAndLog,
                  onReset: _running
                      ? null
                      : () async {
                          await _restoreDnd();
                          if (!mounted) return;
                          _resetSession();
                        },
                ),
                const SizedBox(height: 18),
                _PresetPanel(
                  preset: _preset,
                  focusMinutes: _focusMinutes,
                  breakMinutes: _breakMinutes,
                  running: _running,
                  onPreset: _setPreset,
                  onFocusDelta: _adjustFocus,
                  onBreakDelta: _adjustBreak,
                ),
                const SizedBox(height: 18),
                _FocusStatsRow(
                  items: [
                    _StatItem(
                      'Mode',
                      phaseLabel,
                      Icons.center_focus_strong_rounded,
                    ),
                    _StatItem(
                      'Break',
                      '${_breakMinutes}m',
                      Icons.local_cafe_rounded,
                    ),
                    _StatItem('Score', '$score', Icons.shield_rounded),
                  ],
                ),
                const SizedBox(height: 18),
                _RecentSessions(
                  key: ValueKey(_refresh),
                  future: data.studySessionsSince(
                    DateTime.now().subtract(const Duration(days: 14)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DndPill extends StatelessWidget {
  const _DndPill({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: active ? 0.20 : 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active
                ? Icons.do_not_disturb_on_rounded
                : Icons.notifications_paused_rounded,
            color: Colors.white,
            size: 16,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({
    required this.subject,
    required this.running,
    required this.dndActive,
    required this.score,
    required this.distractions,
    required this.onDistraction,
  });

  final TextEditingController subject;
  final bool running;
  final bool dndActive;
  final int score;
  final int distractions;
  final VoidCallback? onDistraction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Column(
        children: [
          TextField(
            controller: subject,
            enabled: !running,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
            decoration: InputDecoration(
              labelText: 'Course or topic',
              labelStyle: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
              ),
              prefixIcon: const Icon(
                Icons.menu_book_rounded,
                color: Colors.white,
              ),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.10),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: AppColors.aqua, width: 1.4),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _LockSignal(
                  icon: dndActive
                      ? Icons.lock_rounded
                      : Icons.lock_open_rounded,
                  label: dndActive
                      ? 'Notifications muted'
                      : 'Calm screen ready',
                  value: dndActive ? 'Calls allowed' : 'Start to engage',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _LockSignal(
                  icon: Icons.visibility_off_rounded,
                  label: 'Distraction score',
                  value: '$score / 100',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onDistraction,
            icon: const Icon(Icons.touch_app_rounded),
            label: Text('Distraction taps: $distractions'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
            ),
          ),
        ],
      ),
    );
  }
}

class _LockSignal extends StatelessWidget {
  const _LockSignal({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white, size: 22),
          const SizedBox(height: 10),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.72),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimerCard extends StatelessWidget {
  const _TimerCard({
    required this.phaseLabel,
    required this.remaining,
    required this.progress,
    required this.running,
    required this.phase,
    required this.onStartPause,
    required this.onStop,
    required this.onReset,
  });

  final String phaseLabel;
  final String remaining;
  final double progress;
  final bool running;
  final _FocusPhase phase;
  final VoidCallback onStartPause;
  final VoidCallback? onStop;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final accent = phase == _FocusPhase.focus ? AppColors.aqua : AppColors.gold;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 28,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            height: 238,
            width: 238,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  height: 218,
                  width: 218,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 16,
                    strokeCap: StrokeCap.round,
                    backgroundColor: const Color(0xFFE8ECF4),
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      phaseLabel.toUpperCase(),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppColors.slate,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      remaining,
                      style: Theme.of(context).textTheme.displayMedium
                          ?.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w900,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      running ? 'In session' : 'Ready',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.slate,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onStartPause,
                  icon: Icon(
                    running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(running ? 'Pause' : 'Start'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.violet,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filledTonal(
                onPressed: onStop,
                tooltip: 'Stop and log',
                icon: const Icon(Icons.stop_rounded),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                onPressed: onReset,
                tooltip: 'Reset',
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PresetPanel extends StatelessWidget {
  const _PresetPanel({
    required this.preset,
    required this.focusMinutes,
    required this.breakMinutes,
    required this.running,
    required this.onPreset,
    required this.onFocusDelta,
    required this.onBreakDelta,
  });

  final String preset;
  final int focusMinutes;
  final int breakMinutes;
  final bool running;
  final void Function(String label, int focusMinutes, int breakMinutes)
  onPreset;
  final void Function(int delta) onFocusDelta;
  final void Function(int delta) onBreakDelta;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Session rhythm',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _PresetChip(
                label: '25/5',
                selected: preset == '25/5',
                disabled: running,
                onTap: () => onPreset('25/5', 25, 5),
              ),
              _PresetChip(
                label: '45/10',
                selected: preset == '45/10',
                disabled: running,
                onTap: () => onPreset('45/10', 45, 10),
              ),
              _PresetChip(
                label: '90/15',
                selected: preset == '90/15',
                disabled: running,
                onTap: () => onPreset('90/15', 90, 15),
              ),
              _PresetChip(
                label: 'Custom',
                selected: preset == 'Custom',
                disabled: running,
                onTap: () => onPreset('Custom', focusMinutes, breakMinutes),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StepperTile(
                  title: 'Focus',
                  value: '${focusMinutes}m',
                  running: running,
                  onMinus: () => onFocusDelta(-5),
                  onPlus: () => onFocusDelta(5),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StepperTile(
                  title: 'Break',
                  value: '${breakMinutes}m',
                  running: running,
                  onMinus: () => onBreakDelta(-5),
                  onPlus: () => onBreakDelta(5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: disabled ? null : (_) => onTap(),
      selectedColor: AppColors.violet.withValues(alpha: 0.16),
      labelStyle: TextStyle(
        color: selected ? AppColors.violet : AppColors.ink,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _StepperTile extends StatelessWidget {
  const _StepperTile({
    required this.title,
    required this.value,
    required this.running,
    required this.onMinus,
    required this.onPlus,
  });

  final String title;
  final String value;
  final bool running;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.mist,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppColors.slate,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filledTonal(
                onPressed: running ? null : onMinus,
                icon: const Icon(Icons.remove_rounded),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                onPressed: running ? null : onPlus,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatItem {
  const _StatItem(this.title, this.value, this.icon);

  final String title;
  final String value;
  final IconData icon;
}

class _FocusStatsRow extends StatelessWidget {
  const _FocusStatsRow({required this.items});

  final List<_StatItem> items;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final item in items.indexed) ...[
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: Column(
                children: [
                  Icon(item.$2.icon, color: Colors.white),
                  const SizedBox(height: 8),
                  Text(
                    item.$2.value,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.$2.title,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (item.$1 != items.length - 1) const SizedBox(width: 10),
        ],
      ],
    );
  }
}

class _RecentSessions extends StatelessWidget {
  const _RecentSessions({super.key, required this.future});

  final Future<List<Map<String, dynamic>>> future;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snap) {
        final sessions = snap.data ?? const <Map<String, dynamic>>[];
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Session history',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${sessions.length} logged',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppColors.slate,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!snap.hasData)
                const LinearProgressIndicator()
              else if (sessions.isEmpty)
                Text(
                  'Completed focus sessions will appear here automatically.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.slate),
                )
              else
                ...sessions.take(4).map((session) {
                  final started = DateTime.tryParse(
                    session['started_at'] as String? ?? '',
                  );
                  final seconds = session['duration_seconds'] as int? ?? 0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Container(
                          height: 42,
                          width: 42,
                          decoration: BoxDecoration(
                            color: AppColors.aqua.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.timer_rounded,
                            color: AppColors.mint,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                session['subject'] as String? ??
                                    'Study session',
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              Text(
                                started == null
                                    ? 'Recently'
                                    : DateFormat(
                                        'EEE, MMM d - h:mm a',
                                      ).format(started),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: AppColors.slate),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${seconds ~/ 60}m',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}
