import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/services/notification_service.dart';
import 'providers/app_data_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();

  final theme = ThemeProvider();
  await theme.load();
  final auth = AuthProvider();
  await auth.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeProvider>.value(value: theme),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProxyProvider<AuthProvider, AppDataProvider>(
          create: (_) => AppDataProvider(),
          update: (_, a, prev) {
            final d = prev ?? AppDataProvider();
            d.bindUser(a.userId);
            return d;
          },
        ),
      ],
      child: const AchieveSphereApp(),
    ),
  );
}
