import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';

import '../core/database/app_database.dart';

class AppDataProvider extends ChangeNotifier {
  int? _userId;

  void bindUser(int? id) {
    if (_userId == id) return;
    _userId = id;
    notifyListeners();
  }

  int get _uid {
    final u = _userId;
    if (u == null) throw StateError('No user');
    return u;
  }

  Future<Database> get _db => AppDatabase.instance.database;

  // —— Semesters ——
  Future<List<Map<String, dynamic>>> semesters() async {
    if (_userId == null) return [];
    return (await _db).query('semesters',
        where: 'user_id = ?', whereArgs: [_userId], orderBy: 'id DESC');
  }

  Future<int> addSemester(String name) async {
    final id = await (await _db).insert('semesters', {
      'user_id': _uid,
      'name': name,
      'start_date': DateTime.now().toIso8601String(),
    });
    notifyListeners();
    return id;
  }

  Future<void> deleteSemester(int id) async {
    await (await _db).delete('semesters', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  // —— Timetable ——
  Future<List<Map<String, dynamic>>> timetable({int? semesterId}) async {
    if (_userId == null) return [];
    final db = await _db;
    if (semesterId != null) {
      return db.query('timetable_entries',
          where: 'user_id = ? AND semester_id = ?',
          whereArgs: [_userId, semesterId],
          orderBy: 'day_of_week, start_time');
    }
    return db.query('timetable_entries',
        where: 'user_id = ?', whereArgs: [_userId], orderBy: 'day_of_week, start_time');
  }

  Future<void> addTimetableEntry({
    required String subject,
    required int dayOfWeek,
    required String start,
    required String end,
    String color = '#3B82F6',
    int? semesterId,
  }) async {
    await (await _db).insert('timetable_entries', {
      'user_id': _uid,
      'semester_id': semesterId,
      'subject': subject,
      'day_of_week': dayOfWeek,
      'start_time': start,
      'end_time': end,
      'color_hex': color,
    });
    notifyListeners();
  }

  Future<void> deleteTimetableEntry(int id) async {
    await (await _db).delete('timetable_entries', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  // —— Study sessions (timer) ——
  Future<void> logStudySession({
    required int durationSeconds,
    String? subject,
    DateTime? started,
  }) async {
    final start = started ?? DateTime.now().subtract(Duration(seconds: durationSeconds));
    await (await _db).insert('study_sessions', {
      'user_id': _uid,
      'started_at': start.toIso8601String(),
      'ended_at': DateTime.now().toIso8601String(),
      'duration_seconds': durationSeconds,
      'subject': subject,
    });
    await _touchStudyStreak();
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> studySessionsSince(DateTime from) async {
    if (_userId == null) return [];
    return (await _db).query(
      'study_sessions',
      where: 'user_id = ? AND started_at >= ?',
      whereArgs: [_userId, from.toIso8601String()],
      orderBy: 'started_at DESC',
    );
  }

  Future<int> totalStudySecondsToday() async {
    if (_userId == null) return 0;
    final day = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final rows = await (await _db).rawQuery(
      '''
      SELECT COALESCE(SUM(duration_seconds), 0) as s FROM study_sessions
      WHERE user_id = ? AND date(started_at) = ?
      ''',
      [_userId, day],
    );
    return (rows.first['s'] as int?) ?? 0;
  }

  // —— Study progress ——
  Future<void> upsertStudyProgress({
    required String date,
    required String subject,
    required int planned,
    required int completed,
    int? semesterId,
  }) async {
    final db = await _db;
    final existing = await db.query(
      'study_progress',
      where: 'user_id = ? AND date = ? AND subject = ?',
      whereArgs: [_userId, date, subject],
    );
    if (existing.isEmpty) {
      await db.insert('study_progress', {
        'user_id': _uid,
        'semester_id': semesterId,
        'date': date,
        'subject': subject,
        'planned': planned,
        'completed': completed,
      });
    } else {
      await db.update(
        'study_progress',
        {'planned': planned, 'completed': completed, 'semester_id': semesterId},
        where: 'id = ?',
        whereArgs: [existing.first['id']],
      );
    }
    await _touchStudyStreak();
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> studyProgressRange(
      DateTime from, DateTime to) async {
    if (_userId == null) return [];
    return (await _db).query(
      'study_progress',
      where: 'user_id = ? AND date >= ? AND date <= ?',
      whereArgs: [
        _userId,
        DateFormat('yyyy-MM-dd').format(from),
        DateFormat('yyyy-MM-dd').format(to),
      ],
      orderBy: 'date',
    );
  }

  // —— Exams ——
  Future<void> addExam({
    required String unit,
    required double score,
    required double maxScore,
    int? semesterId,
    String? examDate,
  }) async {
    await (await _db).insert('exams', {
      'user_id': _uid,
      'semester_id': semesterId,
      'unit': unit,
      'score': score,
      'max_score': maxScore,
      'exam_date': examDate ?? DateFormat('yyyy-MM-dd').format(DateTime.now()),
    });
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> exams({int? semesterId}) async {
    if (_userId == null) return [];
    final db = await _db;
    if (semesterId != null) {
      return db.query('exams',
          where: 'user_id = ? AND semester_id = ?',
          whereArgs: [_userId, semesterId],
          orderBy: 'exam_date DESC');
    }
    return db.query('exams',
        where: 'user_id = ?', whereArgs: [_userId], orderBy: 'exam_date DESC');
  }

  Future<void> deleteExam(int id) async {
    await (await _db).delete('exams', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  // —— Fitness ——
  Future<void> logFitness({
    required String activityType,
    double distanceKm = 0,
    int durationMinutes = 0,
    int? reps,
    String? name,
    String? loggedDate,
  }) async {
    await (await _db).insert('fitness_logs', {
      'user_id': _uid,
      'activity_type': activityType,
      'distance_km': distanceKm,
      'duration_minutes': durationMinutes,
      'reps': reps,
      'name': name,
      'logged_date': loggedDate ?? DateFormat('yyyy-MM-dd').format(DateTime.now()),
    });
    await _touchFitnessStreak();
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> fitnessLogsSince(DateTime from) async {
    if (_userId == null) return [];
    return (await _db).query(
      'fitness_logs',
      where: 'user_id = ? AND logged_date >= ?',
      whereArgs: [_userId, DateFormat('yyyy-MM-dd').format(from)],
      orderBy: 'logged_date DESC',
    );
  }

  Future<int> activeMinutesToday() async {
    if (_userId == null) return 0;
    final day = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final rows = await (await _db).rawQuery(
      '''
      SELECT COALESCE(SUM(duration_minutes), 0) as m FROM fitness_logs
      WHERE user_id = ? AND logged_date = ?
      ''',
      [_userId, day],
    );
    return (rows.first['m'] as int?) ?? 0;
  }

  Future<double> totalDistanceKmDay(String day) async {
    if (_userId == null) return 0;
    final rows = await (await _db).rawQuery(
      '''
      SELECT COALESCE(SUM(distance_km), 0) as d FROM fitness_logs
      WHERE user_id = ? AND logged_date = ? AND activity_type IN ('walk','run','cycle')
      ''',
      [_userId, day],
    );
    return (rows.first['d'] as num?)?.toDouble() ?? 0;
  }

  // —— Steps ——
  Future<void> mergeStepsForDay(String day, int steps, double distanceKm) async {
    if (_userId == null) return;
    final db = await _db;
    final existing = await db.query('daily_steps',
        where: 'user_id = ? AND day = ?', whereArgs: [_userId, day]);
    if (existing.isEmpty) {
      await db.insert('daily_steps', {
        'user_id': _uid,
        'day': day,
        'steps': steps,
        'distance_km': distanceKm,
      });
    } else {
      final cur = existing.first['steps'] as int? ?? 0;
      if (steps > cur) {
        await db.update(
          'daily_steps',
          {'steps': steps, 'distance_km': distanceKm},
          where: 'id = ?',
          whereArgs: [existing.first['id']],
        );
      }
    }
    notifyListeners();
  }

  Future<Map<String, dynamic>?> todaySteps() async {
    return dailyStepsFor(DateFormat('yyyy-MM-dd').format(DateTime.now()));
  }

  Future<Map<String, dynamic>?> dailyStepsFor(String day) async {
    if (_userId == null) return null;
    final rows = await (await _db).query('daily_steps',
        where: 'user_id = ? AND day = ?', whereArgs: [_userId, day]);
    return rows.isEmpty ? null : rows.first;
  }

  // —— Food ——
  Future<void> logFood(
    String item,
    int calories, [
    String? day,
    String source = 'manual',
  ]) async {
    final now = DateTime.now();
    await (await _db).insert('food_logs', {
      'user_id': _uid,
      'item_name': item,
      'calories': calories,
      'logged_date': day ?? DateFormat('yyyy-MM-dd').format(now),
      'logged_at': now.toIso8601String(),
      'source': source,
    });
    notifyListeners();
  }

  Future<int> caloriesForDay(String day) async {
    if (_userId == null) return 0;
    final rows = await (await _db).rawQuery(
      '''
      SELECT COALESCE(SUM(calories), 0) as c FROM food_logs
      WHERE user_id = ? AND logged_date = ?
      ''',
      [_userId, day],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<List<Map<String, dynamic>>> foodForDay(String day) async {
    if (_userId == null) return [];
    return (await _db).query('food_logs',
        where: 'user_id = ? AND logged_date = ?',
        whereArgs: [_userId, day],
        orderBy: 'id DESC');
  }

  Future<void> deleteFoodLog(int id) async {
    await (await _db).delete('food_logs', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  // —— Goals ——
  Future<List<Map<String, dynamic>>> goals() async {
    if (_userId == null) return [];
    return (await _db).query('goals', where: 'user_id = ?', whereArgs: [_userId]);
  }

  Future<void> addGoal({
    required String category,
    required String period,
    required double target,
    required String metric,
  }) async {
    await (await _db).insert('goals', {
      'user_id': _uid,
      'category': category,
      'period': period,
      'target': target,
      'metric': metric,
    });
    notifyListeners();
  }

  Future<void> deleteGoal(int id) async {
    await (await _db).delete('goals', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  // —— Streaks ——
  Future<Map<String, dynamic>> streakRow() async {
    if (_userId == null) return {};
    final db = await _db;
    final rows =
        await db.query('streaks', where: 'user_id = ?', whereArgs: [_userId]);
    if (rows.isEmpty) {
      await db.insert('streaks', {
        'user_id': _uid,
        'study_streak': 0,
        'fitness_streak': 0,
      });
      return {
        'study_streak': 0,
        'fitness_streak': 0,
      };
    }
    return rows.first;
  }

  Future<void> _touchStudyStreak() async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final db = await _db;
    var rows =
        await db.query('streaks', where: 'user_id = ?', whereArgs: [_userId]);
    if (rows.isEmpty) {
      await db.insert('streaks', {
        'user_id': _uid,
        'study_streak': 1,
        'fitness_streak': 0,
        'last_study_day': today,
      });
      return;
    }
    final last = rows.first['last_study_day'] as String?;
    int streak = rows.first['study_streak'] as int? ?? 0;
    if (last == today) return;
    final yesterday = DateFormat('yyyy-MM-dd')
        .format(DateTime.now().subtract(const Duration(days: 1)));
    if (last == yesterday) {
      streak += 1;
    } else {
      streak = 1;
    }
    await db.update(
      'streaks',
      {'study_streak': streak, 'last_study_day': today},
      where: 'user_id = ?',
      whereArgs: [_userId],
    );
  }

  Future<void> _touchFitnessStreak() async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final db = await _db;
    var rows =
        await db.query('streaks', where: 'user_id = ?', whereArgs: [_userId]);
    if (rows.isEmpty) {
      await db.insert('streaks', {
        'user_id': _uid,
        'study_streak': 0,
        'fitness_streak': 1,
        'last_fitness_day': today,
      });
      return;
    }
    final last = rows.first['last_fitness_day'] as String?;
    int streak = rows.first['fitness_streak'] as int? ?? 0;
    if (last == today) return;
    final yesterday = DateFormat('yyyy-MM-dd')
        .format(DateTime.now().subtract(const Duration(days: 1)));
    if (last == yesterday) {
      streak += 1;
    } else {
      streak = 1;
    }
    await db.update(
      'streaks',
      {'fitness_streak': streak, 'last_fitness_day': today},
      where: 'user_id = ?',
      whereArgs: [_userId],
    );
  }

  /// 0–1 combined score for mascot mood
  Future<double> mascotEnergyScore() async {
    if (_userId == null) return 0;
    final now = DateTime.now();
    final from = now.subtract(const Duration(days: 7));
    final progress = await studyProgressRange(from, now);
    double studyRatio = 0;
    if (progress.isNotEmpty) {
      var p = 0, c = 0;
      for (final row in progress) {
        p += row['planned'] as int? ?? 0;
        c += row['completed'] as int? ?? 0;
      }
      if (p > 0) studyRatio = (c / p).clamp(0, 1).toDouble();
    }
    final sessions = await studySessionsSince(from);
    final studyMinutes = sessions.fold<int>(
        0, (a, b) => a + ((b['duration_seconds'] as int? ?? 0) ~/ 60));
    final studyNorm = (studyMinutes / (7 * 60)).clamp(0, 1).toDouble();

    final fit = await fitnessLogsSince(from);
    final fitNorm = (fit.length / 14).clamp(0, 1).toDouble();

    return ((studyRatio * 0.4) + (studyNorm * 0.35) + (fitNorm * 0.25))
        .clamp(0.0, 1.0);
  }

  /// Today's study_progress rows aggregated (tasks/items).
  Future<Map<String, int>> todayStudyTaskTotals() async {
    if (_userId == null) return {'planned': 0, 'completed': 0};
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final rows = await (await _db).query(
      'study_progress',
      where: 'user_id = ? AND date = ?',
      whereArgs: [_userId, today],
    );
    var p = 0, c = 0;
    for (final r in rows) {
      p += r['planned'] as int? ?? 0;
      c += r['completed'] as int? ?? 0;
    }
    return {'planned': p, 'completed': c};
  }

  /// Focus minutes logged via timer in the last 7 days.
  Future<int> rollingWeekStudyMinutes() async {
    final from = DateTime.now().subtract(const Duration(days: 7));
    final sessions = await studySessionsSince(from);
    var sec = 0;
    for (final s in sessions) {
      sec += s['duration_seconds'] as int? ?? 0;
    }
    return sec ~/ 60;
  }

  /// Rough "XP" for gamification: study minutes (7d) + completed tasks (7d) + fitness logs (7d).
  Future<int> estimateWeeklyXp() async {
    if (_userId == null) return 0;
    final from = DateTime.now().subtract(const Duration(days: 7));
    final progress = await studyProgressRange(from, DateTime.now());
    var completed = 0;
    for (final r in progress) {
      completed += r['completed'] as int? ?? 0;
    }
    final min = await rollingWeekStudyMinutes();
    final fit = await fitnessLogsSince(from);
    return min * 2 + completed * 15 + fit.length * 25;
  }
}
