import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'achieve_sphere.db');
      _db = await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            email TEXT NOT NULL UNIQUE,
            password_hash TEXT NOT NULL,
            salt TEXT NOT NULL,
            created_at TEXT NOT NULL,
            calorie_goal INTEGER DEFAULT 2000
          )
        ''');
        await db.execute('''
          CREATE TABLE semesters (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            name TEXT NOT NULL,
            start_date TEXT,
            end_date TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE timetable_entries (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            semester_id INTEGER,
            subject TEXT NOT NULL,
            day_of_week INTEGER NOT NULL,
            start_time TEXT NOT NULL,
            end_time TEXT NOT NULL,
            color_hex TEXT NOT NULL DEFAULT '#3B82F6'
          )
        ''');
        await db.execute('''
          CREATE TABLE study_sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            started_at TEXT NOT NULL,
            ended_at TEXT,
            duration_seconds INTEGER NOT NULL,
            subject TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE study_progress (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            semester_id INTEGER,
            date TEXT NOT NULL,
            subject TEXT NOT NULL,
            planned INTEGER NOT NULL,
            completed INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE exams (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            semester_id INTEGER,
            unit TEXT NOT NULL,
            score REAL NOT NULL,
            max_score REAL NOT NULL,
            exam_date TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE fitness_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            activity_type TEXT NOT NULL,
            distance_km REAL DEFAULT 0,
            duration_minutes INTEGER DEFAULT 0,
            reps INTEGER,
            name TEXT,
            logged_date TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE food_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            item_name TEXT NOT NULL,
            calories INTEGER NOT NULL,
            logged_date TEXT NOT NULL,
            logged_at TEXT,
            source TEXT DEFAULT 'manual'
          )
        ''');
        await db.execute('''
          CREATE TABLE goals (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            category TEXT NOT NULL,
            period TEXT NOT NULL,
            target REAL NOT NULL,
            metric TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE daily_steps (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            day TEXT NOT NULL,
            steps INTEGER NOT NULL DEFAULT 0,
            distance_km REAL DEFAULT 0,
            UNIQUE(user_id, day)
          )
        ''');
        await db.execute('''
          CREATE TABLE streaks (
            user_id INTEGER PRIMARY KEY,
            study_streak INTEGER DEFAULT 0,
            fitness_streak INTEGER DEFAULT 0,
            last_study_day TEXT,
            last_fitness_day TEXT
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE food_logs ADD COLUMN logged_at TEXT');
          await db.execute(
            "ALTER TABLE food_logs ADD COLUMN source TEXT DEFAULT 'manual'",
          );
        }
      },
    );
    return _db!;
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
