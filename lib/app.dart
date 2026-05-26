import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/shell/main_shell.dart';

class AchieveSphereApp extends StatelessWidget {
  const AchieveSphereApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<ThemeProvider, AuthProvider>(
      builder: (context, theme, auth, _) {
        return MaterialApp(
          title: 'AchieveSphere',
          debugShowCheckedModeBanner: false,
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: theme.isDark ? ThemeMode.dark : ThemeMode.light,
          home: auth.isLoggedIn ? const MainShell() : const LoginScreen(),
        );
      },
    );
  }
}
