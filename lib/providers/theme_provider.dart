import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  static const _key = 'theme_dark';
  bool _dark = true;

  bool get isDark => _dark;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _dark = p.getBool(_key) ?? true;
    notifyListeners();
  }

  Future<void> toggle() async {
    _dark = !_dark;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_key, _dark);
    notifyListeners();
  }
}
