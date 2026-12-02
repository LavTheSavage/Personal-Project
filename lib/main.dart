import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/task_repository.dart';
import 'services/notification_service.dart';
import 'state/task_controller.dart';
import 'theme.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repo = await TaskRepository.open();
  await NotificationService.instance.init();
  runApp(ProviderScope(
    overrides: [repositoryProvider.overrideWithValue(repo)],
    child: const LelApp(),
  ));
}

class LelApp extends StatelessWidget {
  const LelApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Lel',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeMode.system,
        home: const HomePage(),
      );
}
