import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/task_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'services/notification_service.dart';
import 'services/sync_service.dart';
import 'state/task_controller.dart';
import 'theme.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repo = await TaskRepository.open();
  await NotificationService.instance.init();
  if (supabaseUrl.isNotEmpty) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
    SyncService.enabled = true;
  }
  runApp(ProviderScope(
    overrides: [repositoryProvider.overrideWithValue(repo)],
    child: const NudgeApp(),
  ));
}

class NudgeApp extends StatelessWidget {
  const NudgeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Nudge',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeMode.system,
        home: const HomePage(),
      );
}
