import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';
import 'package:context_app_v2/features/dashboard/presentation/recent_controller.dart';
import 'package:context_app_v2/features/dashboard/presentation/folder_detail_screen.dart'
    show LinkItem;
import 'package:context_app_v2/features/notes/domain/note_model.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:timeago/timeago.dart' as timeago;

class RecentScreen extends ConsumerWidget {
  const RecentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recentState = ref.watch(recentControllerProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Recent Activity',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(recentControllerProvider.notifier).refresh(),
        child: recentState.when(
          data: (items) {
            if (items.isEmpty) {
              return _buildEmptyState(theme, colorScheme);
            }

            // Check if any items are from the last 24h
            final now = DateTime.now();
            final cutOff = now.subtract(const Duration(hours: 24));
            final hasNewItems = items.any((item) {
              final date = (item as dynamic).updatedAt as DateTime?;
              return date != null && date.isAfter(cutOff);
            });

            return ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 12),
              itemCount: items.length + (hasNewItems ? 0 : 1),
              itemBuilder: (context, index) {
                if (!hasNewItems && index == 0) {
                  return Container(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: colorScheme.secondaryContainer, width: 1),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline,
                            color: colorScheme.secondary, size: 20),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'No new activity in 24h — showing latest items',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final item = items[hasNewItems ? index : index - 1];
                if (item is FolderModel) {
                  return _buildFolderTile(context, item, theme, colorScheme);
                } else if (item is LinkModel) {
                  return LinkItem(
                    link: item,
                    isLast: index == items.length - 1,
                    onTap: () => _launchURL(item.url),
                  );
                } else if (item is NoteModel) {
                  return _buildNoteTile(context, item, theme, colorScheme);
                }
                return const SizedBox();
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, stack) => Center(child: Text('Error: $err')),
        ),
      ),
    );
  }

  Future<void> _launchURL(String urlString) async {
    String finalUrl = urlString.trim();
    if (!finalUrl.startsWith('http')) finalUrl = 'https://$finalUrl';
    final uri = Uri.tryParse(finalUrl);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildEmptyState(ThemeData theme, ColorScheme colorScheme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history_rounded,
              size: 64, color: colorScheme.outlineVariant),
          const SizedBox(height: 16),
          Text(
            'No recent activity',
            style: theme.textTheme.titleMedium?.copyWith(
              color: colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFolderTile(BuildContext context, FolderModel folder,
      ThemeData theme, ColorScheme colorScheme) {
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: folder.uiColor.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(folder.icon, color: folder.uiColor, size: 20),
      ),
      title: Text(
        folder.title,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Row(
        children: [
          Text(
            'Folder',
            style:
                theme.textTheme.bodySmall?.copyWith(color: colorScheme.outline),
          ),
          const SizedBox(width: 8),
          Text(
            '•',
            style:
                theme.textTheme.bodySmall?.copyWith(color: colorScheme.outline),
          ),
          const SizedBox(width: 8),
          Text(
            timeago.format(folder.updatedAt, allowFromNow: true),
            style:
                theme.textTheme.bodySmall?.copyWith(color: colorScheme.outline),
          ),
        ],
      ),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: () {
        context.goNamed(
          'folder_detail',
          pathParameters: {'fid': folder.id},
          extra: {
            'title': folder.title,
            'color': folder.color,
          },
        );
      },
    );
  }

  Widget _buildNoteTile(BuildContext context, NoteModel note, ThemeData theme,
      ColorScheme colorScheme) {
    final priority = NotePriority.fromValue(note.priority);
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color:
              priority.resolveColor(theme.brightness).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(Icons.note_rounded, color: colorScheme.primary, size: 20),
      ),
      title: Text(
        note.title,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: priority
                  .resolveColor(theme.brightness)
                  .withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              priority.code,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: priority.resolveColor(theme.brightness),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '•',
            style:
                theme.textTheme.bodySmall?.copyWith(color: colorScheme.outline),
          ),
          const SizedBox(width: 8),
          Text(
            timeago.format(note.updatedAt, allowFromNow: true),
            style:
                theme.textTheme.bodySmall?.copyWith(color: colorScheme.outline),
          ),
        ],
      ),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: () {
        context.goNamed(
          'note_editor',
          pathParameters: {
            'fid': note.folderId,
            'noteId': note.id,
          },
          extra: {
            'note': note,
          },
        );
      },
    );
  }
}
