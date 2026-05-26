import 'dart:async';

import 'package:intl/intl.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../providers/app_data_provider.dart';

class StepTracker {
  StepTracker(this._data);
  final AppDataProvider _data;
  StreamSubscription<StepCount>? _sub;

  Future<bool> ensurePermission() async {
    final status = await Permission.activityRecognition.request();
    return status.isGranted;
  }

  Future<void> _applySteps(int totalDeviceSteps) async {
    final p = await SharedPreferences.getInstance();
    const keyDay = 'step_base_day';
    const keyBase = 'step_base_val';
    final day = DateFormat('yyyy-MM-dd').format(DateTime.now());
    if (p.getString(keyDay) != day) {
      await p.setString(keyDay, day);
      await p.setInt(keyBase, totalDeviceSteps);
    }
    final base = p.getInt(keyBase) ?? totalDeviceSteps;
    final daily = (totalDeviceSteps - base).clamp(0, 200000);
    final km = daily * 0.0008;
    await _data.mergeStepsForDay(day, daily, km);
  }

  Future<void> startListening() async {
    await _sub?.cancel();
    if (!await ensurePermission()) return;
    _sub = Pedometer.stepCountStream.listen((StepCount e) {
      unawaited(_applySteps(e.steps));
    });
  }

  void dispose() {
    _sub?.cancel();
  }
}
