import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';
import 'package:context_app_v2/features/dashboard/presentation/dashboard_controller.dart';
import 'package:context_app_v2/features/dashboard/presentation/folder_detail_controller.dart'
    show LinkSortOption;
import 'package:context_app_v2/features/dashboard/presentation/trash_screen.dart';
import 'package:context_app_v2/features/share/presentation/share_controller.dart';
import 'package:context_app_v2/features/links/presentation/link_inspector_sheet.dart';

final dashboardSearchQueryProvider =
    StateProvider.autoDispose<String>((ref) => '');

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  final Set<String> _selectedIds = {};
  bool get _isSelectionMode => _selectedIds.isNotEmpty;
  LinkSortOption _folderSort = LinkSortOption.newest;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(shareControllerProvider).init(context);
    });
  }

  void _toggleSelection(String id) {
    if (id == FolderModel.inboxId) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Inbox cannot be selected")),
        );
      }
      return;
    }

    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedIds.clear();
    });
  }

  void _deleteSelected() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Delete ${_selectedIds.length} items?"),
        content: const Text("These will be moved to the Trash Bin."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              final ids = Set<String>.from(_selectedIds);
              ref.read(dashboardControllerProvider.notifier).deleteFolders(ids);
              _clearSelection();
              Navigator.pop(ctx);

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text("${ids.length} items moved to Trash"),
                ),
              );
            },
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }

  void _showLinkInspector() {
    if (_selectedIds.length != 1) return;

    final selectedId = _selectedIds.first;
    final dashboardData = ref.read(dashboardControllerProvider).value;
    if (dashboardData == null) return;

    try {
      final link = dashboardData.allLinks.firstWhere((l) => l.id == selectedId);

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => LinkInspectorSheet(link: link),
      );
    } catch (e) {
      // Ignore
    }
  }

  void _showFolderSheet(BuildContext context, {FolderModel? folder}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (ctx) => _FolderSheet(existingFolder: folder),
    );
  }

  Future<void> _launchURL(String urlString) async {
    String finalUrl = urlString.trim();
    if (!finalUrl.startsWith('http')) finalUrl = 'https://$finalUrl';
    final uri = Uri.tryParse(finalUrl);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Could not launch $urlString")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboardState = ref.watch(dashboardControllerProvider);
    final searchQuery = ref.watch(dashboardSearchQueryProvider);
    final isSearching = searchQuery.isNotEmpty;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_isSelectionMode) {
          _clearSelection();
        } else if (isSearching) {
          ref.read(dashboardSearchQueryProvider.notifier).state = '';
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: null,
        drawer: const _DashboardDrawer(),
        floatingActionButton: _isSelectionMode
            ? null
            : FloatingActionButton.extended(
                onPressed: () => _showFolderSheet(context),
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
                icon: const Icon(Icons.create_new_folder),
                label: const Text('New Folder'),
              ),
        body: SafeArea(
          child: dashboardState.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => Center(child: Text('Error: $err')),
            data: (data) {
              final allFolders = data.folders;
              final allLinks = data.allLinks;

              // Split inbox from rest, sort rest, then recombine
              final filteredFolders = allFolders.where((folder) {
                return folder.title
                    .toLowerCase()
                    .contains(searchQuery.toLowerCase());
              }).toList();

              final inbox = filteredFolders.where((f) => f.isInbox).toList();
              final rest = filteredFolders.where((f) => !f.isInbox).toList();
              rest.sort((a, b) => _folderSort == LinkSortOption.newest
                  ? b.updatedAt.compareTo(a.updatedAt)
                  : a.updatedAt.compareTo(b.updatedAt));
              final visibleFolders = [...inbox, ...rest];

              final visibleLinks = isSearching
                  ? allLinks.where((link) {
                      return link.title
                              .toLowerCase()
                              .contains(searchQuery.toLowerCase()) ||
                          link.url
                              .toLowerCase()
                              .contains(searchQuery.toLowerCase());
                    }).toList()
                  : <LinkModel>[];

              final hasResults =
                  visibleFolders.isNotEmpty || visibleLinks.isNotEmpty;

              return AnimationLimiter(
                child: CustomScrollView(
                  slivers: [
                    // --- CORRECTED SLIVER APP BAR ---
                    // Moved buttons back to 'actions' to ensure visibility
                    SliverAppBar(
                      floating: true,
                      snap: true,
                      automaticallyImplyLeading: false,
                      backgroundColor: _isSelectionMode
                          ? colorScheme.primaryContainer
                          : Colors.transparent,
                      surfaceTintColor: Colors.transparent,

                      // 1. LEADING
                      leading: _isSelectionMode
                          ? IconButton(
                              icon: Icon(Icons.close,
                                  color: colorScheme.onPrimaryContainer),
                              onPressed: _clearSelection,
                            )
                          : null,

                      // 2. TITLE (Text Only)
                      title: _isSelectionMode
                          ? Text(
                              "${_selectedIds.length} Selected",
                              style: TextStyle(
                                  color: colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.bold),
                            )
                          : _InboxSearchBar(
                              onOpenDrawer: () =>
                                  _scaffoldKey.currentState?.openDrawer(),
                              onProfileTap: () => context.push('/settings'),
                            ),

                      // 3. ACTIONS (Buttons Here = Guaranteed Visibility)
                      actions: _isSelectionMode
                          ? [
                              // Edit Button (Only visible if 1 item selected)
                              if (_selectedIds.length == 1)
                                IconButton(
                                  icon: Icon(Icons.edit_outlined,
                                      color: colorScheme.onPrimaryContainer),
                                  tooltip: "Edit Link",
                                  onPressed: _showLinkInspector,
                                ),

                              // Move Button
                              IconButton(
                                icon: Icon(Icons.drive_file_move_outline,
                                    color: colorScheme.onPrimaryContainer),
                                onPressed: () {
                                  _showFolderSheet(context);
                                },
                              ),

                              // Delete Button
                              IconButton(
                                icon: Icon(Icons.delete_outline,
                                    color: colorScheme.error),
                                onPressed: _deleteSelected,
                              ),
                            ]
                          : null,
                    ),

                    // Spacer below search bar
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 8),
                    ),

                    if (!hasResults && isSearching)
                      SliverFillRemaining(
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.search_off,
                                  size: 64, color: theme.colorScheme.outline),
                              const SizedBox(height: 16),
                              Text("No results found",
                                  style: TextStyle(
                                      color: theme.colorScheme.outline)),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      // FOLDERS SECTION HEADER with sort button
                      if (visibleFolders.isNotEmpty && !isSearching)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("Folders",
                                    style: theme.textTheme.titleSmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.5)),
                                IconButton(
                                  icon: Icon(
                                    _folderSort == LinkSortOption.newest
                                        ? Icons.arrow_downward
                                        : Icons.arrow_upward,
                                    size: 18,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                  tooltip: _folderSort == LinkSortOption.newest
                                      ? 'Newest First'
                                      : 'Oldest First',
                                  onPressed: () {
                                    setState(() {
                                      _folderSort =
                                          _folderSort == LinkSortOption.newest
                                              ? LinkSortOption.oldest
                                              : LinkSortOption.newest;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (visibleFolders.isNotEmpty) ...[
                        if (isSearching)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(24, 16, 16, 8),
                              child: Text("FOLDERS",
                                  style: TextStyle(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12)),
                            ),
                          ),
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final folder = visibleFolders[index];
                                final isSelected =
                                    _selectedIds.contains(folder.id);
                                final activeCount = allLinks
                                    .where((l) => l.folderId == folder.id)
                                    .length;

                                return AnimationConfiguration.staggeredList(
                                  position: index,
                                  duration: const Duration(milliseconds: 375),
                                  child: SlideAnimation(
                                    verticalOffset: 50.0,
                                    child: FadeInAnimation(
                                      child: Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 6),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: colorScheme
                                                .surfaceContainerHighest
                                                .withValues(alpha: 0.4),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                          ),
                                          child: _InboxItem(
                                            folder: folder,
                                            itemCount: activeCount,
                                            isSelected: isSelected,
                                            isSelectionMode: _isSelectionMode,
                                            onEdit: () => _showFolderSheet(
                                                context,
                                                folder: folder),
                                            onSelect: () =>
                                                _toggleSelection(folder.id),
                                            onTap: () {
                                              if (_isSelectionMode) {
                                                _toggleSelection(folder.id);
                                              } else {
                                                context.pushNamed(
                                                    'folder_detail',
                                                    pathParameters: {
                                                      'fid': folder.id
                                                    },
                                                    extra: folder);
                                              }
                                            },
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                              childCount: visibleFolders.length,
                            ),
                          ),
                        ),
                      ],

                      // LINKS (Corrected List with Animations + Gestures)
                      if (visibleLinks.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 24, 16, 8),
                            child: Text("LINKS",
                                style: TextStyle(
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12)),
                          ),
                        ),
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final link = visibleLinks[index];
                              final isSelected = _selectedIds.contains(link.id);

                              final parentFolder = allFolders.firstWhere(
                                  (f) => f.id == link.folderId,
                                  orElse: () => FolderModel(
                                        id: 'unknown',
                                        title: 'Unknown',
                                        iconCodePoint: Icons.folder.codePoint,
                                        color: Colors.grey.toARGB32(),
                                        itemsCount: 0,
                                        createdAt: DateTime.now(),
                                        updatedAt: DateTime.now(),
                                        deletedAt: null,
                                      ));

                              return AnimationConfiguration.staggeredList(
                                position: index + visibleFolders.length,
                                duration: const Duration(milliseconds: 375),
                                child: SlideAnimation(
                                  verticalOffset: 50.0,
                                  child: FadeInAnimation(
                                    // REPLACED LISTTILE WITH CUSTOM GESTURE HANDLER
                                    child: Material(
                                      color: isSelected
                                          ? colorScheme.primaryContainer
                                              .withValues(alpha: 0.5)
                                          : Colors.transparent,
                                      child: InkWell(
                                        onLongPress: () =>
                                            _toggleSelection(link.id),
                                        onTap: () {
                                          if (_isSelectionMode) {
                                            _toggleSelection(link.id);
                                          } else {
                                            _launchURL(link.url);
                                          }
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 24, vertical: 12),
                                          child: Row(
                                            children: [
                                              // Leading Icon
                                              (link.imageUrl != null &&
                                                      link.imageUrl!.isNotEmpty)
                                                  ? Container(
                                                      width: 48,
                                                      height: 48,
                                                      decoration: BoxDecoration(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(8),
                                                        image: DecorationImage(
                                                          image: NetworkImage(
                                                              link.imageUrl!),
                                                          fit: BoxFit.cover,
                                                        ),
                                                      ),
                                                    )
                                                  : (isSelected
                                                      ? Icon(Icons.check_circle,
                                                          color: colorScheme
                                                              .primary)
                                                      : Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .all(8),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: colorScheme
                                                                .surfaceContainerHighest,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        8),
                                                          ),
                                                          child: Icon(
                                                              Icons.link,
                                                              color: colorScheme
                                                                  .primary,
                                                              size: 20),
                                                        )),
                                              const SizedBox(width: 16),
                                              // Text Content
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(link.title,
                                                        style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold)),
                                                    Text(
                                                        "${parentFolder.title} • ${link.domain ?? link.url}",
                                                        style: TextStyle(
                                                          color: colorScheme
                                                              .onSurfaceVariant,
                                                          fontSize: 12,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                            childCount: visibleLinks.length,
                          ),
                        ),
                      ],
                    ],
                    const SliverToBoxAdapter(child: SizedBox(height: 100)),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _InboxSearchBar extends ConsumerWidget {
  final VoidCallback onOpenDrawer;
  final VoidCallback onProfileTap;

  const _InboxSearchBar(
      {required this.onOpenDrawer, required this.onProfileTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final user = FirebaseAuth.instance.currentUser;

    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Row(
        children: [
          const SizedBox(width: 4),
          IconButton(
            icon: Icon(Icons.menu, color: colorScheme.onSurfaceVariant),
            onPressed: onOpenDrawer,
          ),
          Expanded(
            child: TextField(
              onChanged: (val) {
                ref.read(dashboardSearchQueryProvider.notifier).state = val;
              },
              decoration: const InputDecoration(
                hintText: 'Search Folders & Links...',
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              ),
              style: TextStyle(fontSize: 16, color: colorScheme.onSurface),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: GestureDetector(
              onTap: onProfileTap,
              child: CircleAvatar(
                radius: 16,
                backgroundColor: colorScheme.primary,
                backgroundImage: user?.photoURL != null
                    ? NetworkImage(user!.photoURL!)
                    : null,
                child: user?.photoURL == null
                    ? Text(user?.email?[0].toUpperCase() ?? 'U',
                        style: TextStyle(color: colorScheme.onPrimary))
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InboxItem extends ConsumerWidget {
  final FolderModel folder;
  final int itemCount;
  final bool isSelected;
  final bool isSelectionMode;
  final VoidCallback onEdit;
  final VoidCallback onSelect;
  final VoidCallback onTap;

  const _InboxItem({
    required this.folder,
    required this.itemCount,
    required this.isSelected,
    required this.isSelectionMode,
    required this.onEdit,
    required this.onSelect,
    required this.onTap,
  });

  String _formatTime(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inDays < 1) {
      return "${date.hour}:${date.minute.toString().padLeft(2, '0')}";
    }
    if (diff.inDays < 7) {
      return [
        'Mon',
        'Tue',
        'Wed',
        'Thu',
        'Fri',
        'Sat',
        'Sun'
      ][date.weekday - 1];
    }
    return "${[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ][date.month - 1]} ${date.day}";
  }

  String get _countText {
    if (itemCount == 0) return "No items";
    if (itemCount == 1) return "1 item";
    return "$itemCount items";
  }

  void _showOptions(BuildContext context, WidgetRef ref) {
    if (folder.isInbox) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("The Inbox cannot be modified."),
      ));
      return;
    }

    if (isSelectionMode) {
      onSelect();
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .outline
                    .withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.edit,
                    color: Theme.of(context).colorScheme.primary, size: 22),
              ),
              title: Text("Edit Folder",
                  style: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                      color: Theme.of(context).colorScheme.onSurface)),
              onTap: () {
                Navigator.pop(ctx);
                onEdit();
              },
            ),
            const Divider(indent: 16, endIndent: 16, height: 8),
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.delete_rounded,
                    color: Colors.redAccent, size: 22),
              ),
              title: const Text("Delete Folder",
                  style: TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
              onTap: () {
                Navigator.pop(ctx);
                ref
                    .read(dashboardControllerProvider.notifier)
                    .deleteFolder(folder.id);
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: () => _showOptions(context, ref),
        child: Container(
          color: isSelected
              ? colorScheme.primaryContainer.withValues(alpha: 0.5)
              : null,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isSelected)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Center(
                      child: Icon(Icons.check_circle,
                          color: colorScheme.primary, size: 45)),
                )
              else
                Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: folder.uiColor.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                      folder.isInbox ? Icons.inbox_rounded : folder.icon,
                      color: folder.uiColor,
                      size: 24),
                ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            folder.title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          _formatTime(folder.updatedAt),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _countText,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardDrawer extends ConsumerWidget {
  const _DashboardDrawer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardState = ref.watch(dashboardControllerProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Drawer(
      backgroundColor: colorScheme.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 16, 24),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.layers,
                        color: colorScheme.onPrimaryContainer),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    'Context',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(indent: 28, endIndent: 28),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 28, bottom: 8),
              child: Text(
                'FOLDERS',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.outline,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            Expanded(
              child: dashboardState.maybeWhen(
                data: (data) => ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: data.folders.length,
                  itemBuilder: (context, index) {
                    final folder = data.folders[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: ListTile(
                        leading: Icon(folder.icon, color: folder.uiColor),
                        title: Text(folder.title),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          context.pushNamed(
                            'folder_detail',
                            pathParameters: {'fid': folder.id},
                            extra: folder,
                          );
                        },
                      ),
                    );
                  },
                ),
                orElse: () => const SizedBox(),
              ),
            ),
            const Divider(indent: 28, endIndent: 28),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ListTile(
                leading: Icon(Icons.delete_outline,
                    color: colorScheme.onSurfaceVariant),
                title: const Text('Trash Bin'),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const TrashScreen()));
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ListTile(
                leading: const Icon(Icons.settings),
                title: const Text('Settings'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                onTap: () {
                  Navigator.pop(context);
                  context.push('/settings');
                },
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Text(
                  'v1.1.0',
                  style: TextStyle(color: colorScheme.outline, fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FolderSheet extends ConsumerStatefulWidget {
  final FolderModel? existingFolder;

  const _FolderSheet({this.existingFolder});

  @override
  ConsumerState<_FolderSheet> createState() => _FolderSheetState();
}

class _FolderSheetState extends ConsumerState<_FolderSheet> {
  late TextEditingController _controller;
  late Color _selectedColor;

  @override
  void initState() {
    super.initState();
    _controller =
        TextEditingController(text: widget.existingFolder?.title ?? '');
    _selectedColor = widget.existingFolder != null
        ? Color(widget.existingFolder!.color)
        : const Color(0xFF6C63FF);
  }

  void _submit() {
    if (_controller.text.isNotEmpty) {
      final colorValue = _selectedColor.toARGB32();

      if (widget.existingFolder != null) {
        ref.read(dashboardControllerProvider.notifier).editFolder(
              widget.existingFolder!,
              title: _controller.text,
              color: colorValue,
            );
      } else {
        ref.read(dashboardControllerProvider.notifier).addFolder(
              title: _controller.text,
              color: colorValue,
              icon: Icons.folder,
            );
      }
      Navigator.pop(context);
    }
  }

  void _openColorPicker(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) {
        Color tempColor = _selectedColor;
        return AlertDialog(
          title: const Text('Select Color'),
          content: SingleChildScrollView(
            child: ColorPicker(
              pickerColor: tempColor,
              onColorChanged: (color) => tempColor = color,
              pickerAreaHeightPercent: 0.7,
              enableAlpha: false,
              displayThumbColor: true,
              paletteType: PaletteType.hsvWithHue,
              labelTypes: const [],
              pickerAreaBorderRadius:
                  const BorderRadius.all(Radius.circular(12)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                setState(() => _selectedColor = tempColor);
                Navigator.of(ctx).pop();
              },
              child: const Text('Select'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;
    final theme = Theme.of(context);
    final isEdit = widget.existingFolder != null;

    return Padding(
      padding: EdgeInsets.only(
          left: 24, right: 24, top: 24, bottom: bottomPadding + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isEdit ? "Edit Folder" : "New Folder",
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            TextField(
              controller: _controller,
              autofocus: true,
              style: TextStyle(color: theme.colorScheme.onSurface),
              decoration: InputDecoration(
                labelText: "Folder Name",
                prefixIcon: const Icon(Icons.folder_open),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                      BorderSide(color: theme.colorScheme.primary, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 32),
            Text("Appearance",
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => _openColorPicker(context),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: theme.colorScheme.outline.withValues(alpha: 0.1),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                          color: _selectedColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: _selectedColor.withValues(alpha: 0.4),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            )
                          ]),
                      child: Icon(
                        Icons.palette,
                        color: _selectedColor.computeLuminance() > 0.5
                            ? Colors.black
                            : Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Folder Color",
                            style: theme.textTheme.bodyLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            "Tap to customize",
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: theme.colorScheme.outline),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: theme.colorScheme.outline),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 40),
            FilledButton.icon(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
              ),
              icon: Icon(isEdit ? Icons.save : Icons.add_circle_outline),
              label: Text(
                isEdit ? "Update Folder" : "Create Folder",
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            )
          ],
        ),
      ),
    );
  }
}
