import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../features/dashboard/domain/folder_model.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/dashboard/presentation/folder_detail_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/data/auth_repository.dart';
import 'package:context_app_v2/features/settings/presentation/settings_screen.dart'; // Import

part 'app_router.g.dart';

@riverpod
GoRouter goRouter(Ref ref) {
  // 1. Watch the auth state. If it changes, the router rebuilds.
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/',
    debugLogDiagnostics: true,

    // 2. Pass the auth state value to the redirect function
    redirect: (context, state) {
      final isLoggedIn = authState.valueOrNull != null;
      final isLoggingIn = state.uri.toString() == '/login';

      if (!isLoggedIn && !isLoggingIn) {
        // Redirect to login if not logged in
        return '/login';
      }

      if (isLoggedIn && isLoggingIn) {
        // Redirect to dashboard if already logged in but trying to go to login
        return '/';
      }

      return null; // No redirect needed
    },

    routes: [
      GoRoute(
        path: '/settings',
        name: 'settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/',
        name: 'dashboard',
        builder: (context, state) => const DashboardScreen(),
        routes: [
          GoRoute(
            path: 'folder/:fid',
            name: 'folder_detail',
            builder: (context, state) {
              final folderId = state.pathParameters['fid']!;
              final folder = state.extra as FolderModel?;
              return FolderDetailScreen(folderId: folderId, folder: folder);
            },
          ),
        ],
      ),
    ],
  );
}
