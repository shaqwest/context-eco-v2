import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'core/router/app_router.dart';
import 'firebase_options.dart';
import 'core/theme/theme_controller.dart'; // Import this!

import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await Hive.initFlutter();

  Hive.registerAdapter(FolderModelImplAdapter());
  Hive.registerAdapter(LinkModelImplAdapter());

  await Hive.openBox<FolderModel>('folders');
  await Hive.openBox<LinkModel>('links');

  // --- NEW: Open Settings Box ---
  await Hive.openBox('settings');

  // await MockDataGenerator.regenerate();

  runApp(const ProviderScope(child: ContextApp()));
}

class ContextApp extends ConsumerWidget {
  const ContextApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);
    // --- NEW: Watch Theme ---
    final themeMode = ref.watch(themeControllerProvider);

    return MaterialApp.router(
      title: 'Context',
      routerConfig: router,
      debugShowCheckedModeBanner: false,

      // --- NEW: Theme Config ---
      themeMode: themeMode, // This switches it live!

      // Light Theme
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorSchemeSeed: const Color(0xFF6C63FF),
        scaffoldBackgroundColor: const Color(0xFFF5F5FA),
      ),

      // Dark Theme (Our Command Center Vibe)
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF1E1E2C),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF6C63FF),
          secondary: Color(0xFF00B894),
          surface: Color(0xFF2D2D3A),
        ),
      ),
    );
  }
}
