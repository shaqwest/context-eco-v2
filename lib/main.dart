import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

import 'features/dashboard/presentation/dashboard_screen.dart';
import 'features/dashboard/presentation/folder_detail_screen.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'features/dashboard/domain/folder_model.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/data/auth_repository.dart';

// --- NEW IMPORTS ---
import 'features/share/presentation/bulk_import_screen.dart';
import 'features/dashboard/presentation/search_screen.dart';
import 'features/settings/presentation/privacy_policy_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable high-resolution touch event sampling for 120Hz screens.
  // This tells the engine to poll at the display's native framerate.
  GestureBinding.instance.resamplingEnabled = true;

  // Prefer portrait orientation to avoid layout jank on orientation change.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const ProviderScope(child: MyApp()));
}

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final isLoggedIn = authState.value != null;
      final isLoggingIn = state.uri.path == '/login';

      if (!isLoggedIn && !isLoggingIn) return '/login';
      if (isLoggedIn && isLoggingIn) return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => const DashboardScreen(),
      ),
      GoRoute(
        path: '/folder/:fid',
        name: 'folder_detail',
        builder: (context, state) {
          final fid = state.pathParameters['fid']!;
          final folder = state.extra as FolderModel?;
          // Note: FolderDetailScreen needs to handle query parameter 'importUrl'
          // if you want the modal to open automatically.
          return FolderDetailScreen(folderId: fid, folder: folder);
        },
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),

      // --- NEW SHARE ROUTES ---
      GoRoute(
        path: '/add_link',
        name: 'add_link_screen',
        redirect: (context, state) {
          // Redirect single link share to Inbox, passing URL as query param
          final url = state.extra as String;
          return '/folder/inbox?importUrl=${Uri.encodeComponent(url)}';
        },
      ),
      GoRoute(
        path: '/bulk_import',
        name: 'bulk_import_screen',
        builder: (context, state) {
          final urls = state.extra as List<String>;
          return BulkImportScreen(urls: urls);
        },
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: '/privacy_policy',
        builder: (context, state) => const PrivacyPolicyScreen(),
      ),
    ],
  );
});

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'Context',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C63FF),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8F9FE),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C63FF),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF121212),
      ),
      themeMode: themeMode,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
