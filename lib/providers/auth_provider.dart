import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../core/database/app_database.dart';
import '../core/utils/crypto_util.dart';

class AuthProvider extends ChangeNotifier {
  static const _userKey = 'current_user_id';
  int? _userId;
  String? _email;

  int? get userId => _userId;
  String? get email => _email;
  bool get isLoggedIn => _userId != null;

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    final id = p.getInt(_userKey);
    if (id != null) {
      final db = await AppDatabase.instance.database;
      final rows = await db.query('users', where: 'id = ?', whereArgs: [id]);
      if (rows.isNotEmpty) {
        _userId = id;
        _email = rows.first['email'] as String?;
      } else {
        await p.remove(_userKey);
      }
    }
    notifyListeners();
  }

  Future<String?> signUp(String email, String password) async {
    final db = await AppDatabase.instance.database;
    final salt = generateSalt();
    final hash = hashPassword(password, salt);
    try {
      final id = await db.insert('users', {
        'email': email.trim().toLowerCase(),
        'password_hash': hash,
        'salt': salt,
        'created_at': DateTime.now().toIso8601String(),
      });
      await _persistSession(id, email.trim().toLowerCase());
      return null;
    } on DatabaseException catch (e) {
      if (e.toString().contains('UNIQUE')) {
        return 'An account with this email already exists.';
      }
      return 'Could not create account.';
    }
  }

  Future<String?> login(String email, String password) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
    );
    if (rows.isEmpty) return 'Invalid email or password.';
    final row = rows.first;
    final salt = row['salt'] as String;
    final stored = row['password_hash'] as String;
    if (hashPassword(password, salt) != stored) {
      return 'Invalid email or password.';
    }
    await _persistSession(row['id'] as int, row['email'] as String);
    return null;
  }

  Future<void> logout() async {
    _userId = null;
    _email = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_userKey);
    notifyListeners();
  }

  Future<void> _persistSession(int id, String email) async {
    _userId = id;
    _email = email;
    final p = await SharedPreferences.getInstance();
    await p.setInt(_userKey, id);
    notifyListeners();
  }

  Future<int?> getCalorieGoal() async {
    if (_userId == null) return null;
    final db = await AppDatabase.instance.database;
    final rows = await db.query('users',
        columns: ['calorie_goal'], where: 'id = ?', whereArgs: [_userId]);
    if (rows.isEmpty) return 2000;
    return rows.first['calorie_goal'] as int? ?? 2000;
  }

  Future<void> setCalorieGoal(int goal) async {
    if (_userId == null) return;
    final db = await AppDatabase.instance.database;
    await db.update('users', {'calorie_goal': goal},
        where: 'id = ?', whereArgs: [_userId]);
    notifyListeners();
  }
}
