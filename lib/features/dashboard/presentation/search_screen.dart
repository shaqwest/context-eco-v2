import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:context_app_v2/features/dashboard/presentation/dashboard_controller.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/presentation/search_state.dart';
import 'package:context_app_v2/features/notes/domain/note_model.dart';
import 'package:go_router/go_router.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _searchCtrl = TextEditingController();
  final _focusNode = FocusNode();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  List<LinkModel> _filteredLinks(List<LinkModel> allLinks) {
    final selectedTags = ref.read(selectedTagsProvider);
    final datePreset = ref.read(datePresetProvider);
    final customRange = ref.read(customDateRangeProvider);
    final range = effectiveDateRange(datePreset, customRange);

    return allLinks.where((link) {
      // Text filter
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        final matchesText = link.title.toLowerCase().contains(q) ||
            link.url.toLowerCase().contains(q) ||
            link.description.toLowerCase().contains(q);
        if (!matchesText) return false;
      }

      // Tag filter (OR — any selected tag must be present)
      if (selectedTags.isNotEmpty) {
        final hasTag = link.tags.any((t) => selectedTags.contains(t));
        if (!hasTag) return false;
      }

      // Date filter
      if (range != null) {
        if (datePreset == DatePreset.olderThan6Months) {
          if (link.createdAt.isAfter(range.end)) return false;
        } else {
          if (link.createdAt.isBefore(range.start) ||
              link.createdAt.isAfter(range.end)) {
            return false;
          }
        }
      }

      return true;
    }).toList();
  }

  /// Filter folders by query text.
  List<FolderModel> _filteredFolders(List<FolderModel> allFolders) {
    if (_query.isEmpty) return [];
    final q = _query.toLowerCase();
    return allFolders
        .where((f) => f.title.toLowerCase().contains(q) && !f.isInbox)
        .toList();
  }

  /// Build a breadcrumb string for a folder.
  String _folderBreadcrumb(FolderModel folder, List<FolderModel> allFolders) {
    final folderMap = {for (final f in allFolders) f.id: f};
    final path = <String>[];
    String? currentId = folder.parentFolderId;
    while (currentId != null && folderMap.containsKey(currentId)) {
      path.insert(0, folderMap[currentId]!.title);
      currentId = folderMap[currentId]!.parentFolderId;
    }
    return path.isEmpty ? 'Root' : path.join(' > ');
  }

  /// Build a breadcrumb string for a link.
  String _linkBreadcrumb(LinkModel link, List<FolderModel> allFolders) {
    final folderMap = {for (final f in allFolders) f.id: f};
    final parentFolder = folderMap[link.folderId];
    if (parentFolder == null) return '';
    final path = <String>[];
    String? currentId = link.folderId;
    while (currentId != null && folderMap.containsKey(currentId)) {
      path.insert(0, folderMap[currentId]!.title);
      currentId = folderMap[currentId]!.parentFolderId;
    }
    return path.join(' > ');
  }

  Set<String> _allTags(List<LinkModel> links, List<NoteModel> notes) {
    final tags = <String>{};
    for (final link in links) {
      tags.addAll(link.tags);
    }
    for (final note in notes) {
      tags.addAll(note.tags);
    }
    return tags;
  }

  List<NoteModel> _filteredNotes(List<NoteModel> allNotes) {
    final selectedTags = ref.read(selectedTagsProvider);
    final datePreset = ref.read(datePresetProvider);
    final customRange = ref.read(customDateRangeProvider);
    final range = effectiveDateRange(datePreset, customRange);

    return allNotes.where((note) {
      // Text filter
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        final matchesText = note.title.toLowerCase().contains(q) ||
            note.content.toLowerCase().contains(q) ||
            note.tags.any((t) => t.toLowerCase().contains(q));
        if (!matchesText) return false;
      }

      // Tag filter (OR)
      if (selectedTags.isNotEmpty) {
        final hasTag = note.tags.any((t) => selectedTags.contains(t));
        if (!hasTag) return false;
      }

      // Date filter
      if (range != null) {
        if (datePreset == DatePreset.olderThan6Months) {
          if (note.createdAt.isAfter(range.end)) return false;
        } else {
          if (note.createdAt.isBefore(range.start) ||
              note.createdAt.isAfter(range.end)) {
            return false;
          }
        }
      }

      return true;
    }).toList();
  }

  void _onSearch(String q) {
    setState(() => _query = q);
  }

  void _submitSearch(String q) {
    if (q.trim().isNotEmpty) {
      ref.read(recentSearchesProvider.notifier).add(q.trim());
    }
  }

  void _runRecent(String q) {
    _searchCtrl.text = q;
    _searchCtrl.selection = TextSelection.collapsed(offset: q.length);
    _onSearch(q);
    _submitSearch(q);
  }

  // ──────────────── Tags Sheet ────────────────
  void _showTagsSheet(Set<String> allTags) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => _TagsSheet(
        allTags: allTags.toList()..sort(),
        selectedTags: ref.read(selectedTagsProvider),
        onChanged: (tags) {
          ref.read(selectedTagsProvider.notifier).state = tags;
          setState(() {});
        },
      ),
    );
  }

  // ──────────────── Date Sheet ────────────────
  void _showDateSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => _DateSheet(
        currentPreset: ref.read(datePresetProvider),
        onSelected: (preset) async {
          if (preset == DatePreset.custom) {
            Navigator.pop(ctx);
            final picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
              builder: (context, child) => Theme(
                data: Theme.of(context),
                child: child!,
              ),
            );
            if (picked != null) {
              ref.read(customDateRangeProvider.notifier).state =
                  DateRange(picked.start, picked.end);
              ref.read(datePresetProvider.notifier).state = DatePreset.custom;
              setState(() {});
            }
          } else {
            ref.read(datePresetProvider.notifier).state = preset;
            setState(() {});
            Navigator.pop(ctx);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dashboardData = ref.watch(dashboardControllerProvider).valueOrNull;
    final allLinks = dashboardData?.allLinks ?? [];
    final allFolders = dashboardData?.folders ?? [];
    final allNotes = dashboardData?.allNotes ?? [];
    final allTags = _allTags(allLinks, allNotes);
    final selectedTags = ref.watch(selectedTagsProvider);
    final datePreset = ref.watch(datePresetProvider);
    final recentSearches = ref.watch(recentSearchesProvider);

    final isFiltering = _query.isNotEmpty ||
        selectedTags.isNotEmpty ||
        datePreset != DatePreset.anyTime;
    final linkResults = isFiltering ? _filteredLinks(allLinks) : <LinkModel>[];
    final folderResults =
        isFiltering ? _filteredFolders(allFolders) : <FolderModel>[];
    final noteResults = isFiltering ? _filteredNotes(allNotes) : <NoteModel>[];

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // ─── TOP BAR ───
            Container(
              padding: const EdgeInsets.fromLTRB(4, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back, color: colorScheme.onSurface),
                    onPressed: () {
                      // Clear filters on exit
                      ref.read(selectedTagsProvider.notifier).state = {};
                      ref.read(datePresetProvider.notifier).state =
                          DatePreset.anyTime;
                      ref.read(customDateRangeProvider.notifier).state = null;
                      Navigator.pop(context);
                    },
                  ),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      focusNode: _focusNode,
                      onChanged: _onSearch,
                      onSubmitted: _submitSearch,
                      style:
                          TextStyle(fontSize: 16, color: colorScheme.onSurface),
                      decoration: InputDecoration(
                        hintText: 'Search links...',
                        hintStyle:
                            TextStyle(color: colorScheme.onSurfaceVariant),
                        border: InputBorder.none,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    IconButton(
                      icon: Icon(Icons.close,
                          color: colorScheme.onSurfaceVariant),
                      onPressed: () {
                        _searchCtrl.clear();
                        _onSearch('');
                      },
                    ),
                ],
              ),
            ),
            Divider(
                height: 1, color: colorScheme.outline.withValues(alpha: 0.15)),

            // ─── FILTER CHIPS ───
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                children: [
                  _FilterChip(
                    label: 'Tags',
                    isActive: selectedTags.isNotEmpty,
                    onTap: () => _showTagsSheet(allTags),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Date',
                    isActive: datePreset != DatePreset.anyTime,
                    onTap: _showDateSheet,
                  ),
                ],
              ),
            ),
            Divider(
                height: 1, color: colorScheme.outline.withValues(alpha: 0.1)),

            // ─── BODY ───
            Expanded(
              child: isFiltering
                  ? _buildResults(linkResults, folderResults, noteResults,
                      allFolders, theme, colorScheme)
                  : _buildRecent(recentSearches, theme, colorScheme),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecent(
      List<String> recents, ThemeData theme, ColorScheme colorScheme) {
    if (recents.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color:
                    colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.search_rounded,
                  size: 64, color: colorScheme.outline.withValues(alpha: 0.4)),
            ),
            const SizedBox(height: 24),
            Text("Find what you need",
                style: theme.textTheme.titleMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text("Search by title, URL, or notes",
                style: theme.textTheme.bodySmall?.copyWith(
                    color:
                        colorScheme.onSurfaceVariant.withValues(alpha: 0.6))),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 8, top: 4),
          child: Text("Recent Searches",
              style: theme.textTheme.labelLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600)),
        ),
        ...recents.map((q) => ListTile(
              leading: Icon(Icons.history, color: colorScheme.onSurfaceVariant),
              title: Text(q),
              trailing: IconButton(
                icon: Icon(Icons.close, size: 18, color: colorScheme.outline),
                onPressed: () =>
                    ref.read(recentSearchesProvider.notifier).remove(q),
              ),
              onTap: () => _runRecent(q),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            )),
      ],
    );
  }

  Widget _buildResults(
      List<LinkModel> linkResults,
      List<FolderModel> folderResults,
      List<NoteModel> noteResults,
      List<FolderModel> allFolders,
      ThemeData theme,
      ColorScheme colorScheme) {
    if (linkResults.isEmpty && folderResults.isEmpty && noteResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color:
                    colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.search_off_rounded,
                  size: 64, color: colorScheme.outline.withValues(alpha: 0.4)),
            ),
            const SizedBox(height: 24),
            Text("No results found",
                style: theme.textTheme.titleMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text("Try different keywords or tags",
                style: theme.textTheme.bodySmall?.copyWith(
                    color:
                        colorScheme.onSurfaceVariant.withValues(alpha: 0.6))),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
        // --- FOLDER RESULTS ---
        if (folderResults.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 8, top: 4),
            child: Text("Folders",
                style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600)),
          ),
          ...folderResults.map((folder) {
            final breadcrumb = _folderBreadcrumb(folder, allFolders);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              elevation: 0,
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: folder.uiColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(folder.icon, color: folder.uiColor),
                ),
                title: Text(folder.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  breadcrumb,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, color: colorScheme.onSurfaceVariant),
                ),
                trailing: Icon(Icons.chevron_right, color: colorScheme.outline),
                onTap: () {
                  // Clear filters before moving context
                  ref.read(selectedTagsProvider.notifier).state = {};
                  ref.read(datePresetProvider.notifier).state =
                      DatePreset.anyTime;
                  ref.read(customDateRangeProvider.notifier).state = null;

                  context.goNamed('folder_detail', pathParameters: {
                    'fid': folder.id
                  }, extra: {
                    'title': folder.title,
                    'color': folder.color,
                  });
                },
              ),
            );
          }),
        ],

        // --- LINK RESULTS ---
        if (linkResults.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 8, top: 4),
            child: Text("Links",
                style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600)),
          ),
          ...linkResults.map((link) {
            final breadcrumb = _linkBreadcrumb(link, allFolders);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              elevation: 0,
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: link.imageUrl != null && link.imageUrl!.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(link.imageUrl!,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(Icons.link,
                                      color: colorScheme.onPrimaryContainer),
                                )),
                      )
                    : Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.link,
                            color: colorScheme.onPrimaryContainer),
                      ),
                title: Text(link.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (breadcrumb.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Row(
                          children: [
                            Icon(Icons.folder_outlined,
                                size: 12, color: colorScheme.onSurfaceVariant),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                breadcrumb,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11,
                                    color: colorScheme.primary
                                        .withValues(alpha: 0.7)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Text(link.domain ?? link.url,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12, color: colorScheme.onSurfaceVariant)),
                    if (link.tags.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 4,
                          children: link.tags
                              .take(3)
                              .map((t) => Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primaryContainer
                                          .withValues(alpha: 0.5),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(t,
                                        style: TextStyle(
                                            fontSize: 10,
                                            color: colorScheme
                                                .onPrimaryContainer)),
                                  ))
                              .toList(),
                        ),
                      ),
                  ],
                ),
                onTap: () {
                  // Clear filters before moving context
                  ref.read(selectedTagsProvider.notifier).state = {};
                  ref.read(datePresetProvider.notifier).state =
                      DatePreset.anyTime;
                  ref.read(customDateRangeProvider.notifier).state = null;

                  context.goNamed('folder_detail',
                      pathParameters: {'fid': link.folderId});
                },
              ),
            );
          }),
        ],

        // --- NOTE RESULTS ---
        if (noteResults.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 8, top: 4),
            child: Text("Notes",
                style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600)),
          ),
          ...noteResults.map((note) {
            final folderMap = {for (final f in allFolders) f.id: f};
            final parentFolder = folderMap[note.folderId];
            final breadcrumb = parentFolder != null
                ? _folderBreadcrumb(parentFolder, allFolders)
                : '';
            final priority = NotePriority.fromValue(note.priority);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              elevation: 0,
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: priority
                        .resolveColor(theme.brightness)
                        .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.note_rounded, color: colorScheme.primary),
                ),
                title: Text(note.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (breadcrumb.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Row(
                          children: [
                            Icon(Icons.folder_outlined,
                                size: 12, color: colorScheme.onSurfaceVariant),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                breadcrumb,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11,
                                    color: colorScheme.primary
                                        .withValues(alpha: 0.7)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: priority
                                .resolveColor(theme.brightness)
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            priority.displayLabel,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: priority.resolveColor(theme.brightness),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (note.tags.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 4,
                          children: note.tags
                              .take(3)
                              .map((t) => Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primaryContainer
                                          .withValues(alpha: 0.5),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(t,
                                        style: TextStyle(
                                            fontSize: 10,
                                            color: colorScheme
                                                .onPrimaryContainer)),
                                  ))
                              .toList(),
                        ),
                      ),
                  ],
                ),
                onTap: () {
                  // Clear filters before moving context
                  ref.read(selectedTagsProvider.notifier).state = {};
                  ref.read(datePresetProvider.notifier).state =
                      DatePreset.anyTime;
                  ref.read(customDateRangeProvider.notifier).state = null;

                  context.goNamed('note_editor', pathParameters: {
                    'fid': note.folderId,
                    'noteId': note.id,
                  }, extra: {
                    'note': note,
                    'folderName': parentFolder?.title,
                  });
                },
              ),
            );
          }),
        ],
      ],
    );
  }
}

// ═══════════════════════════════════════════
//  Filter Chip Widget
// ═══════════════════════════════════════════
class _FilterChip extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? colorScheme.primaryContainer
              : colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive
                ? colorScheme.primary.withValues(alpha: 0.3)
                : colorScheme.outline.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: isActive
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.arrow_drop_down,
              size: 18,
              color: isActive
                  ? colorScheme.onPrimaryContainer
                  : colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════
//  Tags Bottom Sheet
// ═══════════════════════════════════════════
class _TagsSheet extends StatefulWidget {
  final List<String> allTags;
  final Set<String> selectedTags;
  final ValueChanged<Set<String>> onChanged;

  const _TagsSheet({
    required this.allTags,
    required this.selectedTags,
    required this.onChanged,
  });

  @override
  State<_TagsSheet> createState() => _TagsSheetState();
}

class _TagsSheetState extends State<_TagsSheet> {
  late Set<String> _selected;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _selected = Set.from(widget.selectedTags);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final filtered = widget.allTags
        .where((t) => t.toLowerCase().contains(_filter.toLowerCase()))
        .toList();

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 8, 0),
            child: Row(
              children: [
                Text("Tags",
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Search
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
            child: TextField(
              onChanged: (v) => setState(() => _filter = v),
              decoration: InputDecoration(
                hintText: 'Search for tags',
                hintStyle: TextStyle(color: colorScheme.outline),
                border: InputBorder.none,
                isDense: true,
              ),
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ),
          Divider(color: colorScheme.outline.withValues(alpha: 0.15)),

          // Tag list
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text("No tags found",
                  style: TextStyle(color: colorScheme.onSurfaceVariant)),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.45),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: filtered.length,
                itemBuilder: (context, i) {
                  final tag = filtered[i];
                  final isChecked = _selected.contains(tag);
                  return CheckboxListTile(
                    value: isChecked,
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selected.add(tag);
                        } else {
                          _selected.remove(tag);
                        }
                      });
                      widget.onChanged(_selected);
                    },
                    title: Text(tag),
                    secondary: Icon(Icons.label_outline,
                        color: colorScheme.onSurfaceVariant),
                    controlAffinity: ListTileControlAffinity.trailing,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  );
                },
              ),
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════
//  Date Bottom Sheet
// ═══════════════════════════════════════════
class _DateSheet extends StatelessWidget {
  final DatePreset currentPreset;
  final ValueChanged<DatePreset> onSelected;

  const _DateSheet({required this.currentPreset, required this.onSelected});

  static const _options = [
    (DatePreset.anyTime, 'Any time'),
    (DatePreset.today, 'Today'),
    (DatePreset.thisWeek, 'This week'),
    (DatePreset.thisMonth, 'This month'),
    (DatePreset.olderThan6Months, 'Older than 6 months'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 8, 12),
            child: Row(
              children: [
                Text("Date",
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Presets
          ..._options.map((opt) => RadioListTile<DatePreset>(
                value: opt.$1,
                groupValue: currentPreset,
                onChanged: (v) => onSelected(v!),
                title: Text(opt.$2),
              )),

          // Custom range
          ListTile(
            leading: Icon(Icons.date_range, color: colorScheme.primary),
            title: Text("Custom range",
                style: TextStyle(color: colorScheme.primary)),
            onTap: () => onSelected(DatePreset.custom),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
