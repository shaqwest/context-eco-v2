import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// CRITICAL: Import Firestore Repo
import 'package:context_app_v2/features/dashboard/data/firestore_dashboard_repository.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';
import 'package:context_app_v2/features/dashboard/presentation/dashboard_controller.dart';
import 'package:timeago/timeago.dart' as timeago;

final trashProvider = FutureProvider.autoDispose<List<dynamic>>((ref) async {
  final repo = ref.watch(dashboardRepositoryProvider);
  return repo.getTrashedItems();
});

class TrashScreen extends ConsumerWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trashState = ref.watch(trashProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trash Bin'),
        centerTitle: true,
      ),
      body: trashState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Center(child: Text("Error: $e")),
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.delete_outline,
                      size: 64, color: colorScheme.outline),
                  const SizedBox(height: 16),
                  Text("Trash is empty",
                      style: TextStyle(color: colorScheme.outline)),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = items[index];

              String title = '';
              IconData icon = Icons.error;
              Color iconColor = colorScheme.error;
              DateTime? deletedAt;

              if (item is FolderModel) {
                title = item.title;
                icon = Icons.folder;
                iconColor = Color(item.color);
                deletedAt = item.deletedAt;
              } else if (item is LinkModel) {
                title = item.title;
                icon = Icons.link;
                iconColor = colorScheme.primary;
                deletedAt = item.deletedAt;
              }

              return ListTile(
                tileColor:
                    colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                leading: CircleAvatar(
                  backgroundColor: colorScheme.surfaceContainerHighest,
                  child: Icon(icon, color: iconColor),
                ),
                title: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  deletedAt != null
                      ? "Deleted ${timeago.format(deletedAt)}"
                      : "Deleted",
                  style: TextStyle(
                      fontSize: 12, color: colorScheme.onSurfaceVariant),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.restore),
                      tooltip: "Restore",
                      color: colorScheme.primary,
                      onPressed: () async {
                        await ref
                            .read(dashboardRepositoryProvider)
                            .restoreItem(item);
                        ref.invalidate(trashProvider);
                        ref.invalidate(dashboardControllerProvider);

                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text("$title Restored",
                                  style: TextStyle(
                                      color: colorScheme.onInverseSurface,
                                      fontWeight: FontWeight.bold)),
                              backgroundColor: colorScheme.inverseSurface,
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                              margin: const EdgeInsets.all(16),
                            ),
                          );
                        }
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_forever, color: Colors.red),
                      tooltip: "Delete Forever",
                      onPressed: () async {
                        await ref
                            .read(dashboardRepositoryProvider)
                            .hardDeleteItem(item);
                        ref.invalidate(trashProvider);
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
