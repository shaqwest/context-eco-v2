import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../features/dashboard/domain/folder_model.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/dashboard/presentation/folder_detail_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/dashboard/presentation/recent_screen.dart';
import '../presentation/home_shell.dart';
import '../../features/share/presentation/bulk_import_screen.dart';
import '../../features/dashboard/presentation/search_screen.dart';
import '../../features/settings/presentation/privacy_policy_screen.dart';
import '../../features/notes/presentation/note_editor_screen.dart';
import '../../features/notes/domain/note_model.dart';

part 'app_router.g.dart';

@riverpod
GoRouter goRouter(Ref ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/dashboard',
    debugLogDiagnostics: true,
    redirect: (context, state) {
      final isLoggedIn = authState.valueOrNull != null;
      final isLoggingIn = state.uri.toString() == '/login';

      if (!isLoggedIn && !isLoggingIn) return '/login';
      if (isLoggedIn && isLoggingIn) return '/dashboard';
      if (isLoggedIn && state.uri.toString() == '/') return '/dashboard';

      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      StatefulShellRoute(
        builder: (context, state, navigationShell) {
          return HomeShell(navigationShell: navigationShell);
        },
        navigatorContainerBuilder: (context, navigationShell, children) {
          return SlidingStatefulShell(
            navigationShell: navigationShell,
            children: children,
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dashboard',
                name: 'dashboard',
                builder: (context, state) => const DashboardScreen(),
                routes: [
                  GoRoute(
                    path: 'folder/:fid',
                    name: 'folder_detail',
                    builder: (context, state) {
                      final folderId = state.pathParameters['fid']!;
                      final extra = state.extra;
                      FolderModel? folder;
                      Map<String, dynamic>? initialMetadata;

                      if (extra is FolderModel) {
                        folder = extra;
                      } else if (extra is Map<String, dynamic>) {
                        initialMetadata = extra;
                      }

                      return FolderDetailScreen(
                        folderId: folderId,
                        folder: folder,
                        initialMetadata: initialMetadata,
                      );
                    },
                    routes: [
                      GoRoute(
                        path: 'note/:noteId',
                        name: 'note_editor',
                        builder: (context, state) {
                          final folderId = state.pathParameters['fid']!;
                          final extra = state.extra as Map<String, dynamic>?;
                          final note = extra?['note'] as NoteModel?;
                          final folderName = extra?['folderName'] as String?;
                          return NoteEditorScreen(
                            folderId: folderId,
                            existingNote: note,
                            folderName: folderName,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/recent',
                name: 'recent',
                builder: (context, state) => const RecentScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                name: 'settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      // --- ADDITIONAL TOP-LEVEL ROUTES (Non-shell) ---
      GoRoute(
        path: '/search',
        name: 'search',
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: '/bulk_import',
        name: 'bulk_import',
        builder: (context, state) {
          final urls = state.extra as List<String>;
          return BulkImportScreen(urls: urls);
        },
      ),
      GoRoute(
        path: '/privacy_policy',
        name: 'privacy_policy',
        builder: (context, state) => const PrivacyPolicyScreen(),
      ),
      // --- REDIRECTS ---
      GoRoute(
        path: '/add_link',
        name: 'add_link_screen',
        redirect: (context, state) {
          final url = state.extra as String;
          return '/dashboard/folder/inbox?importUrl=${Uri.encodeComponent(url)}';
        },
      ),
    ],
  );
}
