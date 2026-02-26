import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:go_router/go_router.dart';

import 'package:firebase_auth/firebase_auth.dart';

import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/presentation/dashboard_controller.dart';
import 'package:context_app_v2/features/dashboard/presentation/folder_detail_controller.dart'
    show LinkSortOption;
import 'package:context_app_v2/features/dashboard/presentation/trash_screen.dart';
import 'package:context_app_v2/features/share/presentation/share_controller.dart';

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
  bool _hasAnimated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(shareControllerProvider).init(context);
      // Mark animation as done after first frame so rebuilds don't re-animate.
      if (mounted && !_hasAnimated) setState(() => _hasAnimated = true);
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

  void _showFolderSheet(BuildContext context, {FolderModel? folder}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (ctx) => _FolderSheet(existingFolder: folder),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashboardState = ref.watch(dashboardControllerProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_isSelectionMode) {
          _clearSelection();
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: null,
        drawer: const _DashboardDrawer(),
        floatingActionButton: _isSelectionMode
            ? null
            : FloatingActionButton(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                elevation: 4,
                child: const Icon(Icons.add),
                onPressed: () => _showFolderSheet(context),
              ),
        body: SafeArea(
          child: dashboardState.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => Center(child: Text('Error: $err')),
            data: (data) {
              final allFolders = data.folders;
              final allLinks = data.allLinks;

              // Show only root-level folders, sorted
              final inbox = allFolders.where((f) => f.isInbox).toList();
              final rest =
                  allFolders.where((f) => !f.isInbox && f.isRoot).toList();
              rest.sort((a, b) => _folderSort == LinkSortOption.newest
                  ? b.updatedAt.compareTo(a.updatedAt)
                  : a.updatedAt.compareTo(b.updatedAt));
              final visibleFolders = [...inbox, ...rest];

              // Count all items (direct links + subfolders) per folder
              final itemCounts = <String, int>{};
              for (final folder in visibleFolders) {
                final linkCount =
                    allLinks.where((l) => l.folderId == folder.id).length;
                final subfolderCount = allFolders
                    .where((f) => f.parentFolderId == folder.id)
                    .length;
                itemCounts[folder.id] = linkCount + subfolderCount;
              }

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

                      // 3. ACTIONS
                      actions: _isSelectionMode
                          ? [
                              // Edit – only if exactly 1 folder selected
                              if (_selectedIds.length == 1)
                                IconButton(
                                  icon: Icon(Icons.edit_outlined,
                                      color: colorScheme.onPrimaryContainer),
                                  tooltip: 'Edit Folder',
                                  onPressed: () {
                                    final id = _selectedIds.first;
                                    final data = ref
                                        .read(dashboardControllerProvider)
                                        .value;
                                    if (data == null) return;
                                    try {
                                      final folder = data.folders
                                          .firstWhere((f) => f.id == id);
                                      _clearSelection();
                                      _showFolderSheet(context, folder: folder);
                                    } catch (_) {}
                                  },
                                ),
                              // Delete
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

                    // FOLDERS SECTION HEADER with sort button
                    if (visibleFolders.isNotEmpty)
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

                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: _hasAnimated
                          // ── PLAIN list after first render (no animation jank)
                          ? SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final folder = visibleFolders[index];
                                  final isSelected =
                                      _selectedIds.contains(folder.id);
                                  final activeCount =
                                      itemCounts[folder.id] ?? 0;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: colorScheme
                                            .surfaceContainerHighest
                                            .withValues(alpha: 0.4),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: _InboxItem(
                                        folder: folder,
                                        itemCount: activeCount,
                                        isSelected: isSelected,
                                        isSelectionMode: _isSelectionMode,
                                        onEdit: () => _showFolderSheet(context,
                                            folder: folder),
                                        onSelect: () =>
                                            _toggleSelection(folder.id),
                                        onTap: () {
                                          if (_isSelectionMode) {
                                            _toggleSelection(folder.id);
                                          } else {
                                            context.pushNamed('folder_detail',
                                                pathParameters: {
                                                  'fid': folder.id
                                                },
                                                extra: folder);
                                          }
                                        },
                                      ),
                                    ),
                                  );
                                },
                                childCount: visibleFolders.length,
                              ),
                            )
                          // ── ANIMATED list on first load only
                          : AnimationLimiter(
                              child: SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                    final folder = visibleFolders[index];
                                    final isSelected =
                                        _selectedIds.contains(folder.id);
                                    final activeCount =
                                        itemCounts[folder.id] ?? 0;
                                    return AnimationConfiguration.staggeredList(
                                      position: index,
                                      duration:
                                          const Duration(milliseconds: 375),
                                      child: SlideAnimation(
                                        verticalOffset: 50.0,
                                        child: FadeInAnimation(
                                          child: Padding(
                                            padding: const EdgeInsets.only(
                                                bottom: 6),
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
                                                isSelectionMode:
                                                    _isSelectionMode,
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
                    ),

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

    return GestureDetector(
      onTap: () => context.push('/search'),
      child: Container(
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
              child: Text(
                'Search Folders & Links...',
                style: TextStyle(
                    fontSize: 16, color: colorScheme.onSurfaceVariant),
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
        content: Text('The Inbox cannot be modified.'),
      ));
      return;
    }

    if (isSelectionMode) {
      onSelect();
      return;
    }

    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: scheme.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Folder Header Card ───────────────────────────────────
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: folder.uiColor.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(folder.icon, color: folder.uiColor, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            folder.title,
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '$itemCount item${itemCount == 1 ? '' : 's'}',
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: scheme.outline),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // ── Actions ───────────────────────────────────────────────
              _SheetAction(
                icon: Icons.check_box_outlined,
                iconColor: scheme.secondary,
                label: 'Select',
                onTap: () {
                  Navigator.pop(ctx);
                  onSelect();
                },
              ),
              _SheetAction(
                icon: Icons.edit_outlined,
                iconColor: scheme.primary,
                label: 'Edit Folder',
                onTap: () {
                  Navigator.pop(ctx);
                  onEdit();
                },
              ),
              _SheetAction(
                icon: Icons.delete_outline_rounded,
                iconColor: scheme.error,
                label: 'Delete Folder',
                isDestructive: true,
                onTap: () {
                  Navigator.pop(ctx);
                  ref
                      .read(dashboardControllerProvider.notifier)
                      .deleteFolder(folder.id);
                },
              ),
            ],
          ),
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
          child: Slidable(
            enabled: !isSelectionMode && !folder.isInbox,
            key: ValueKey(folder.id),
            endActionPane: ActionPane(
              motion: const ScrollMotion(),
              extentRatio: 0.45,
              children: [
                SlidableAction(
                  onPressed: (_) => onEdit(),
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  icon: Icons.edit_outlined,
                  label: 'Edit',
                ),
                SlidableAction(
                  onPressed: (_) => ref
                      .read(dashboardControllerProvider.notifier)
                      .deleteFolder(folder.id),
                  backgroundColor: colorScheme.error,
                  foregroundColor: colorScheme.onError,
                  icon: Icons.delete_outline,
                  label: 'Delete',
                ),
              ],
            ),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isSelected)
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Center(
                          child: Icon(Icons.check_circle,
                              color: colorScheme.primary, size: 40)),
                    )
                  else
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: folder.uiColor.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                          folder.isInbox ? Icons.inbox_rounded : folder.icon,
                          color: folder.uiColor,
                          size: 20),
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
                                  fontSize: 15,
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
                        const SizedBox(height: 2),
                        Text(
                          _countText,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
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
    final user = FirebaseAuth.instance.currentUser;

    return Drawer(
      backgroundColor: colorScheme.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header: App logo + name ──────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 16, 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.layers_rounded,
                        color: colorScheme.onPrimaryContainer, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Context',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),

            // ── User Profile Card ────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Container(
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    // Avatar
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: colorScheme.primaryContainer,
                      backgroundImage: user?.photoURL != null
                          ? NetworkImage(user!.photoURL!)
                          : null,
                      child: user?.photoURL == null
                          ? Text(
                              (user?.displayName?.isNotEmpty == true
                                      ? user!.displayName![0]
                                      : user?.email?[0] ?? 'U')
                                  .toUpperCase(),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onPrimaryContainer,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    // Name + email
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.displayName ??
                                user?.email?.split('@')[0] ??
                                'User',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user?.email ?? '',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // ── Folders section label ────────────────────────────────────
            Padding(
              padding: const EdgeInsets.only(left: 24, bottom: 6),
              child: Text(
                'FOLDERS',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.outline,
                  letterSpacing: 1.2,
                ),
              ),
            ),

            // ── Folder List ──────────────────────────────────────────────
            Expanded(
              child: dashboardState.maybeWhen(
                data: (data) => ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: data.folders.length,
                  itemBuilder: (context, index) {
                    final folder = data.folders[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: ListTile(
                        leading: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: folder.uiColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(folder.icon,
                              color: folder.uiColor, size: 18),
                        ),
                        title: Text(
                          folder.title,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 8),
                        minLeadingWidth: 0,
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

            // ── Bottom section ───────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                children: [
                  const Divider(),
                  ListTile(
                    leading: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color:
                            colorScheme.errorContainer.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.delete_outline_rounded,
                          color: colorScheme.error, size: 18),
                    ),
                    title: Text('Trash Bin',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w500)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    minLeadingWidth: 0,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const TrashScreen()));
                    },
                  ),
                  ListTile(
                    leading: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: colorScheme.secondaryContainer
                            .withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.settings_outlined,
                          color: colorScheme.secondary, size: 18),
                    ),
                    title: Text('Settings',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w500)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    minLeadingWidth: 0,
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/settings');
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'v1.1.0',
                    style: TextStyle(
                        color: colorScheme.outline.withValues(alpha: 0.5),
                        fontSize: 11),
                  ),
                  const SizedBox(height: 8),
                ],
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
  late int _selectedIconCode;

  // Curated M3 / Gmail-style palette
  static const List<Color> _palette = [
    Color(0xFF6C63FF), // Indigo (default)
    Color(0xFF1A73E8), // Google Blue
    Color(0xFF0B8043), // Green
    Color(0xFF137333), // Dark Green
    Color(0xFFE37400), // Orange
    Color(0xFFD93025), // Red
    Color(0xFFC5221F), // Dark Red
    Color(0xFF8430CE), // Purple
    Color(0xFFE91E63), // Pink
    Color(0xFF009688), // Teal
    Color(0xFF00BCD4), // Cyan
    Color(0xFFFFA000), // Amber
    Color(0xFF795548), // Brown
    Color(0xFF607D8B), // Blue Grey
  ];

  static const List<IconData> _icons = [
    Icons.folder_rounded,
    Icons.work_rounded,
    Icons.school_rounded,
    Icons.home_rounded,
    Icons.favorite_rounded,
    Icons.star_rounded,
    Icons.shopping_cart_rounded,
    Icons.terminal_rounded,
    Icons.flight_rounded,
    Icons.restaurant_rounded,
    Icons.fitness_center_rounded,
    Icons.movie_rounded,
    Icons.music_note_rounded,
    Icons.palette_rounded,
  ];

  @override
  void initState() {
    super.initState();
    _controller =
        TextEditingController(text: widget.existingFolder?.title ?? '');
    _selectedColor = widget.existingFolder != null
        ? Color(widget.existingFolder!.color)
        : const Color(0xFF6C63FF);
    _selectedIconCode =
        widget.existingFolder?.iconCodePoint ?? Icons.folder_rounded.codePoint;
  }

  void _submit() {
    if (_controller.text.isNotEmpty) {
      final colorValue = _selectedColor.toARGB32();

      if (widget.existingFolder != null) {
        ref.read(dashboardControllerProvider.notifier).editFolder(
              widget.existingFolder!,
              title: _controller.text,
              color: colorValue,
              iconCodePoint: _selectedIconCode,
            );
      } else {
        ref.read(dashboardControllerProvider.notifier).addFolder(
              title: _controller.text,
              color: colorValue,
              icon: IconData(_selectedIconCode, fontFamily: 'MaterialIcons'),
            );
      }
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isEdit = widget.existingFolder != null;

    return Padding(
      padding: EdgeInsets.only(
          left: 24, right: 24, top: 12, bottom: bottomPadding + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Title
            Text(
              isEdit ? "Edit Folder" : "New Folder",
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),

            // Folder name input
            TextField(
              controller: _controller,
              autofocus: true,
              style: TextStyle(color: colorScheme.onSurface),
              decoration: InputDecoration(
                labelText: "Folder Name",
                prefixIcon: Icon(
                    IconData(_selectedIconCode, fontFamily: 'MaterialIcons'),
                    color: _selectedColor),
                filled: true,
                fillColor:
                    colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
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
                  borderSide: BorderSide(color: colorScheme.primary, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Icon section
            Row(
              children: [
                Text("Icon",
                    style: theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 50,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _icons.length,
                itemBuilder: (context, index) {
                  final icon = _icons[index];
                  final isActive = _selectedIconCode == icon.codePoint;
                  return Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: GestureDetector(
                      onTap: () =>
                          setState(() => _selectedIconCode = icon.codePoint),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 50,
                        decoration: BoxDecoration(
                          color: isActive
                              ? _selectedColor.withValues(alpha: 0.2)
                              : colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(12),
                          border: isActive
                              ? Border.all(color: _selectedColor, width: 2)
                              : null,
                        ),
                        child: Icon(icon,
                            color: isActive
                                ? _selectedColor
                                : colorScheme.onSurfaceVariant,
                            size: 24),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),

            // Color section
            Text("Color",
                style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),

            // Color grid — 7 per row
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              children: _palette.map((color) {
                final isActive = _selectedColor.toARGB32() == color.toARGB32();
                return GestureDetector(
                  onTap: () => setState(() => _selectedColor = color),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: isActive
                          ? Border.all(color: colorScheme.onSurface, width: 3)
                          : null,
                      boxShadow: isActive
                          ? [
                              BoxShadow(
                                color: color.withValues(alpha: 0.4),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: isActive
                        ? Icon(Icons.check_rounded,
                            color: color.computeLuminance() > 0.5
                                ? Colors.black
                                : Colors.white,
                            size: 18)
                        : null,
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 32),

            // Submit button
            FilledButton.icon(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
              ),
              icon: Icon(isEdit ? Icons.save_rounded : Icons.add_rounded),
              label: Text(
                isEdit ? "Update Folder" : "Create Folder",
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── _NewFolderFab ─────────────────────────────────────────────────────────────

class _NewFolderFab extends StatefulWidget {
  final VoidCallback onPressed;
  const _NewFolderFab({required this.onPressed});

  @override
  State<_NewFolderFab> createState() => _NewFolderFabState();
}

class _NewFolderFabState extends State<_NewFolderFab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 200));
    _scale = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ScaleTransition(
      scale: _scale,
      child: GestureDetector(
        onTap: widget.onPressed,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                colorScheme.primary,
                Color.lerp(colorScheme.primary, colorScheme.tertiary, 0.4)!,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: colorScheme.primary.withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.create_new_folder_rounded,
                  color: colorScheme.onPrimary, size: 20),
              const SizedBox(width: 8),
              Text(
                'New Folder',
                style: TextStyle(
                  color: colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── _SheetAction ──────────────────────────────────────────────────────────────

class _SheetAction extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  const _SheetAction({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 18),
      ),
      minLeadingWidth: 0,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      title: Text(
        label,
        style: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w500,
          color: isDestructive ? colorScheme.error : colorScheme.onSurface,
        ),
      ),
      onTap: onTap,
    );
  }
}
