import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';
import '../domain/folder_model.dart';
import 'folder_detail_controller.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:context_app_v2/core/services/metadata_service.dart';
import 'package:context_app_v2/features/notes/domain/note_model.dart';

class FolderDetailScreen extends ConsumerStatefulWidget {
  final String folderId;
  final FolderModel? folder;
  final Map<String, dynamic>? initialMetadata;

  const FolderDetailScreen({
    super.key,
    required this.folderId,
    this.folder,
    this.initialMetadata,
  });

  @override
  ConsumerState<FolderDetailScreen> createState() => _FolderDetailScreenState();
}

class _FolderDetailScreenState extends ConsumerState<FolderDetailScreen>
    with TickerProviderStateMixin {
  // Search State
  bool _isSearching = false;
  final _searchController = TextEditingController();

  // Sort State
  LinkSortOption _currentSort = LinkSortOption.newest;

  // Selection State (Multi-Select)
  final Set<String> _selectedIds = {};
  bool get _isSelectionMode => _selectedIds.isNotEmpty;

  // Tab State
  late TabController _tabController;
  int _currentTabIndex = 0;

  // Animation guard – staggered animation runs once on first load only.
  bool _hasAnimated = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() => _currentTabIndex = _tabController.index);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_hasAnimated) setState(() => _hasAnimated = true);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  // --- ACTIONS ---

  void _toggleSelection(String id) {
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

  Future<void> _deleteSelected() async {
    final count = _selectedIds.length;
    final ids = Set<String>.from(_selectedIds); // Copy
    _clearSelection();

    await ref
        .read(folderDetailControllerProvider(widget.folderId).notifier)
        .deleteLinks(ids);

    if (mounted) _showPremiumSnackBar(context, "$count items moved to Trash");
  }

  Future<void> _moveSelected(String newParentId) async {
    final count = _selectedIds.length;
    final ids = Set<String>.from(_selectedIds);
    _clearSelection();

    await ref
        .read(folderDetailControllerProvider(widget.folderId).notifier)
        .moveLinks(ids, newParentId);

    if (mounted) _showPremiumSnackBar(context, "$count items moved");
  }

  // --- UI BUILDERS ---

  void _showPremiumSnackBar(BuildContext context, String message) {
    final theme = Theme.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message,
            style: TextStyle(
                color: theme.colorScheme.onInverseSurface,
                fontWeight: FontWeight.bold)),
        backgroundColor: theme.colorScheme.inverseSurface,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  /// Shows the "+" FAB action sheet with "New Folder" and "New Link" options.
  void _showAddMenu(BuildContext context, Color primaryColor) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isInbox = widget.folderId == FolderModel.inboxId;

    showModalBottomSheet(
      context: context,
      backgroundColor: colorScheme.surface,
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
              Text(
                "Create New",
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              // Hide "New Folder" for Inbox — it's a flat link receiver
              if (!isInbox) ...[
                ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.create_new_folder_rounded,
                        color: primaryColor, size: 22),
                  ),
                  title: Text('New Folder',
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  subtitle: Text('Create a subfolder',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: colorScheme.onSurfaceVariant)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showFolderSheet(context, primaryColor: primaryColor);
                  },
                ),
                const SizedBox(height: 4),
              ],
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.add_link_rounded,
                      color: primaryColor, size: 22),
                ),
                title: Text('New Link',
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w600)),
                subtitle: Text('Save a new link',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: colorScheme.onSurfaceVariant)),
                onTap: () {
                  Navigator.pop(ctx);
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: colorScheme.surface,
                    showDragHandle: true,
                    builder: (_) => _AddLinkSheet(
                        folderId: widget.folderId, primaryColor: primaryColor),
                  );
                },
              ),
              const SizedBox(height: 4),
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.note_add_rounded,
                      color: primaryColor, size: 22),
                ),
                title: Text('New Note',
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w600)),
                subtitle: Text('Create a new note',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: colorScheme.onSurfaceVariant)),
                onTap: () {
                  Navigator.pop(ctx);
                  context.pushNamed('note_editor', pathParameters: {
                    'fid': widget.folderId,
                    'noteId': 'new',
                  }, extra: {
                    'folderName': widget.folder?.title ??
                        widget.initialMetadata?['title'] as String? ??
                        'Folder',
                  });
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Shows the folder creation bottom sheet (for subfolders).
  void _showFolderSheet(BuildContext context, {required Color primaryColor}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (ctx) => _SubfolderSheet(
        folderId: widget.folderId,
        primaryColor: primaryColor,
      ),
    );
  }

  void _showLinkOptions(
      BuildContext context, WidgetRef ref, LinkModel link, Color primaryColor) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    showModalBottomSheet(
        context: context,
        backgroundColor: theme.colorScheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) => SafeArea(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colorScheme.outline.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildOptionTile(
                      context,
                      icon: Icons.launch,
                      color: colorScheme.primary,
                      text: 'Open in Browser',
                      onTap: () {
                        Navigator.pop(ctx);
                        _launchURL(context, link.url);
                      },
                    ),
                    _buildOptionTile(
                      context,
                      icon: _selectedIds.contains(link.id)
                          ? Icons.check_circle
                          : Icons.check_circle_outlined,
                      color: colorScheme.secondary,
                      text: _selectedIds.contains(link.id)
                          ? 'Deselect'
                          : 'Select',
                      onTap: () {
                        Navigator.pop(ctx);
                        _toggleSelection(link.id);
                      },
                    ),
                    _buildOptionTile(
                      context,
                      icon: Icons.drive_file_move_rounded,
                      color: Colors.purpleAccent,
                      text: 'Move to...',
                      onTap: () {
                        Navigator.pop(ctx);
                        _showMoveSheet(context, singleLink: link);
                      },
                    ),
                    const Divider(indent: 16, endIndent: 16, height: 24),
                    _buildOptionTile(
                      context,
                      icon: Icons.edit,
                      color: colorScheme.onSurface,
                      text: 'Edit Link',
                      onTap: () {
                        Navigator.pop(ctx);
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          showDragHandle: true,
                          backgroundColor: theme.colorScheme.surface,
                          builder: (_) => _AddLinkSheet(
                            folderId: widget.folderId,
                            primaryColor: primaryColor,
                            existingLink: link,
                          ),
                        );
                      },
                    ),
                    _buildOptionTile(
                      context,
                      icon: Icons.copy,
                      color: colorScheme.onSurface,
                      text: 'Copy URL',
                      onTap: () async {
                        Navigator.pop(ctx);
                        await Clipboard.setData(ClipboardData(text: link.url));
                        if (context.mounted) {
                          _showPremiumSnackBar(context, "URL Copied");
                        }
                      },
                    ),
                    const Divider(indent: 16, endIndent: 16, height: 24),
                    _buildOptionTile(
                      context,
                      icon: Icons.delete_rounded,
                      color: Colors.redAccent,
                      text: 'Delete',
                      isDestructive: true,
                      onTap: () {
                        Navigator.pop(ctx);
                        ref
                            .read(
                                folderDetailControllerProvider(widget.folderId)
                                    .notifier)
                            .deleteLink(link.id);
                        _showPremiumSnackBar(context, "Link deleted");
                      },
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ));
  }

  Widget _buildOptionTile(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String text,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 22),
      ),
      title: Text(
        text,
        style: TextStyle(
          color:
              isDestructive ? color : Theme.of(context).colorScheme.onSurface,
          fontWeight: isDestructive ? FontWeight.bold : FontWeight.w500,
          fontSize: 16,
        ),
      ),
      onTap: onTap,
    );
  }

  void _showMoveSheet(BuildContext context, {LinkModel? singleLink}) {
    final controller =
        ref.read(folderDetailControllerProvider(widget.folderId).notifier);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.scaffoldBackgroundColor,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            return FutureBuilder<List<FolderModel>>(
              future: controller.getAvailableFolders(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                      child: Text("Error loading folders: ${snapshot.error}"));
                }

                final availableFolders = snapshot.data ?? [];

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Text(
                          singleLink != null
                              ? "Move Link"
                              : "Move ${_selectedIds.length} Items",
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Expanded(
                        child: availableFolders.isEmpty
                            ? Center(
                                child: Text("No other folders",
                                    style:
                                        TextStyle(color: colorScheme.outline)))
                            : ListView.separated(
                                controller: scrollController,
                                itemCount: availableFolders.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  final folder = availableFolders[index];
                                  final folderColor = Color(folder.color);
                                  return GestureDetector(
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      if (singleLink != null) {
                                        controller.moveLink(
                                            singleLink, folder.id);
                                        _showPremiumSnackBar(context,
                                            "Moved to ${folder.title}");
                                      } else {
                                        _moveSelected(folder.id);
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: colorScheme
                                            .surfaceContainerHighest
                                            .withValues(alpha: 0.6),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                            color: colorScheme.outline
                                                .withValues(alpha: 0.1)),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: folderColor.withValues(
                                                  alpha: 0.1),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(Icons.folder_rounded,
                                                size: 32, color: folderColor),
                                          ),
                                          const SizedBox(width: 16),
                                          Expanded(
                                            child: Text(folder.title,
                                                style: theme
                                                    .textTheme.titleMedium
                                                    ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.bold)),
                                          ),
                                          Icon(Icons.chevron_right,
                                              color: colorScheme.outline),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                );
              },
            );
          }),
    );
  }

  /// Builds the breadcrumb navigation bar.
  Widget _buildBreadcrumbs(List<FolderModel> breadcrumbs, Color primaryColor) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            // Home button
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                // Pop all the way back to home
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.home_rounded,
                        size: 16, color: colorScheme.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text('Home',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        )),
                  ],
                ),
              ),
            ),
            // Breadcrumb segments
            for (int i = 0; i < breadcrumbs.length; i++) ...[
              Icon(Icons.chevron_right,
                  size: 16, color: colorScheme.outline.withValues(alpha: 0.5)),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: i < breadcrumbs.length - 1
                    ? () {
                        // Navigate to ancestor folder
                        context.goNamed('folder_detail', pathParameters: {
                          'fid': breadcrumbs[i].id
                        }, extra: {
                          'title': breadcrumbs[i].title,
                          'color': breadcrumbs[i].color
                        });
                      }
                    : null, // Current folder - no action
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text(
                    breadcrumbs[i].title,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: i == breadcrumbs.length - 1
                          ? primaryColor
                          : colorScheme.onSurfaceVariant,
                      fontWeight: i == breadcrumbs.length - 1
                          ? FontWeight.bold
                          : FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // --- MAIN BUILD ---
  @override
  Widget build(BuildContext context) {
    final detailState =
        ref.watch(folderDetailControllerProvider(widget.folderId));
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Prioritize folder from state (async), fallback to widget.folder (initial model),
    // or widget.initialMetadata (basic map passed during navigation)
    final effectiveFolder = detailState.value?.folder ?? widget.folder;
    final primaryColor = effectiveFolder?.uiColor ??
        (widget.initialMetadata != null
            ? Color(widget.initialMetadata!['color'] as int)
            : colorScheme.primary);
    final title =
        effectiveFolder?.title ?? widget.initialMetadata?['title'] ?? 'Folder';

    return PopScope(
      canPop: !_isSearching && !_isSelectionMode,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_isSelectionMode) {
          _clearSelection();
        } else if (_isSearching) {
          setState(() {
            _isSearching = false;
            _searchController.clear();
            ref
                .read(folderDetailControllerProvider(widget.folderId).notifier)
                .search('');
          });
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        floatingActionButton: _isSelectionMode
            ? null
            : FloatingActionButton(
                backgroundColor: primaryColor,
                foregroundColor: colorScheme.onPrimary,
                child: const Icon(Icons.add),
                onPressed: () {
                  if (_currentTabIndex == 0) {
                    _showAddMenu(context, primaryColor);
                  } else {
                    // On Notes tab, directly open note editor
                    context.pushNamed('note_editor', pathParameters: {
                      'fid': widget.folderId,
                      'noteId': 'new',
                    }, extra: {
                      'folderName': title,
                    });
                  }
                },
              ),
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverAppBar(
              expandedHeight: _isSearching
                  ? null
                  : (MediaQuery.of(context).size.height * 0.22)
                      .clamp(140.0, 200.0),
              pinned: true,
              backgroundColor: _isSelectionMode
                  ? colorScheme.primaryContainer
                  : theme.scaffoldBackgroundColor,
              leading: IconButton(
                icon: Icon(
                    _isSelectionMode
                        ? Icons.close
                        : (_isSearching
                            ? Icons.arrow_back
                            : Icons.arrow_back_ios_new),
                    color: _isSelectionMode
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSurface),
                onPressed: () {
                  if (_isSelectionMode) {
                    _clearSelection();
                  } else if (_isSearching) {
                    setState(() {
                      _isSearching = false;
                      _searchController.clear();
                      ref
                          .read(folderDetailControllerProvider(widget.folderId)
                              .notifier)
                          .search('');
                    });
                  } else {
                    Navigator.of(context).pop();
                  }
                },
              ),
              actions: _isSelectionMode
                  ? [
                      IconButton(
                        icon: Icon(Icons.drive_file_move_outlined,
                            color: colorScheme.onPrimaryContainer),
                        onPressed: () => _showMoveSheet(context),
                      ),
                      IconButton(
                        icon: Icon(Icons.delete_outline,
                            color: colorScheme.error),
                        onPressed: _deleteSelected,
                      ),
                      const SizedBox(width: 8),
                    ]
                  : [
                      if (!_isSearching) ...[
                        IconButton(
                          icon:
                              Icon(Icons.search, color: colorScheme.onSurface),
                          onPressed: () => setState(() => _isSearching = true),
                        ),
                        IconButton(
                          icon: Icon(
                            _currentSort == LinkSortOption.newest
                                ? Icons.arrow_downward
                                : Icons.arrow_upward,
                            color: colorScheme.onSurface,
                          ),
                          tooltip: _currentSort == LinkSortOption.newest
                              ? 'Newest First'
                              : 'Oldest First',
                          onPressed: () {
                            setState(() {
                              _currentSort =
                                  _currentSort == LinkSortOption.newest
                                      ? LinkSortOption.oldest
                                      : LinkSortOption.newest;
                            });
                            ref
                                .read(folderDetailControllerProvider(
                                        widget.folderId)
                                    .notifier)
                                .sort(_currentSort);
                            _showPremiumSnackBar(
                              context,
                              _currentSort == LinkSortOption.newest
                                  ? '↓ Newest First'
                                  : '↑ Oldest First',
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                      ]
                    ],

              // --- TITLE: inline search or folder name ---
              title: _isSelectionMode
                  ? Text(
                      "${_selectedIds.length} Selected",
                      style: TextStyle(
                          color: colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.bold),
                    )
                  : _isSearching
                      ? Container(
                          height: 38,
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(19),
                          ),
                          child: TextField(
                            controller: _searchController,
                            autofocus: true,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurface,
                              fontSize: 14,
                            ),
                            textAlignVertical: TextAlignVertical.center,
                            decoration: InputDecoration(
                              hintText: _currentTabIndex == 0
                                  ? "Search links & folders..."
                                  : "Search notes...",
                              hintStyle: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurface
                                    .withValues(alpha: 0.4),
                                fontSize: 14,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 10),
                              prefixIcon: Icon(Icons.search,
                                  size: 20,
                                  color: colorScheme.onSurfaceVariant),
                            ),
                            onChanged: (val) {
                              ref
                                  .read(folderDetailControllerProvider(
                                          widget.folderId)
                                      .notifier)
                                  .search(val);
                            },
                          ),
                        )
                      : null,

              // --- FLEXIBLE SPACE: FOLDER HEADER ---
              flexibleSpace: (_isSearching || _isSelectionMode)
                  ? null
                  : FlexibleSpaceBar(
                      centerTitle: true,
                      titlePadding: EdgeInsets.zero,
                      title: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Text(
                            title,
                            style: TextStyle(
                                color: colorScheme.onSurface,
                                fontWeight: FontWeight.bold,
                                fontSize: 20),
                          ),
                        ),
                      ),
                      background: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              primaryColor.withValues(alpha: 0.3),
                              theme.scaffoldBackgroundColor,
                            ],
                          ),
                        ),
                        child: SafeArea(
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Icon(
                                widget.folder?.isInbox == true
                                    ? Icons.inbox_rounded
                                    : (widget.folder?.icon ??
                                        Icons.folder_rounded),
                                size: 56,
                                color: primaryColor.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),

            // --- BREADCRUMBS ---
            detailState.maybeWhen(
              data: (data) => data.breadcrumbs.length > 1
                  ? SliverToBoxAdapter(
                      child: _buildBreadcrumbs(data.breadcrumbs, primaryColor),
                    )
                  : const SliverToBoxAdapter(child: SizedBox.shrink()),
              orElse: () => const SliverToBoxAdapter(child: SizedBox.shrink()),
            ),

            // --- TAB BAR ---
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabBarDelegate(
                tabBar: TabBar(
                  controller: _tabController,
                  indicatorColor: primaryColor,
                  labelColor: primaryColor,
                  unselectedLabelColor: colorScheme.onSurfaceVariant,
                  indicatorWeight: 3,
                  labelStyle: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14),
                  unselectedLabelStyle: const TextStyle(
                      fontWeight: FontWeight.w500, fontSize: 14),
                  tabs: const [
                    Tab(text: 'Folders'),
                    Tab(text: 'Notes'),
                  ],
                ),
                backgroundColor: theme.scaffoldBackgroundColor,
              ),
            ),
          ],
          body: detailState.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => Center(child: Text('Error: \$err')),
            data: (data) {
              return TabBarView(
                controller: _tabController,
                children: [
                  // ═════════ TAB 1: FOLDERS + LINKS ═════════
                  _buildFoldersTab(data, theme, colorScheme, primaryColor),
                  // ═════════ TAB 2: NOTES CARD GRID ═════════
                  _buildNotesTab(data, theme, colorScheme, primaryColor),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Tab 1 content: subfolders + links list
  Widget _buildFoldersTab(dynamic data, ThemeData theme,
      ColorScheme colorScheme, Color primaryColor) {
    final links = data.links as List<LinkModel>;
    final subfolders = data.subfolders as List<FolderModel>;

    if (links.isEmpty && subfolders.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.folder_open_rounded,
                  size: 64, color: colorScheme.outline.withValues(alpha: 0.4)),
            ),
            const SizedBox(height: 24),
            Text('No folders or links',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colorScheme.outline,
                  fontWeight: FontWeight.bold,
                )),
            const SizedBox(height: 8),
            Text('Tap the + button to add items',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.outline.withValues(alpha: 0.6),
                )),
          ],
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // --- SUBFOLDERS SECTION ---
        if (subfolders.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
            child: Text("Folders",
                style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5)),
          ),
          ...subfolders.map((subfolder) => Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                child: Container(
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Slidable(
                    key: ValueKey('folder_\${subfolder.id}'),
                    endActionPane: ActionPane(
                      motion: const ScrollMotion(),
                      extentRatio: 0.2,
                      children: [
                        SlidableAction(
                          onPressed: (_) {
                            ref
                                .read(folderDetailControllerProvider(
                                        widget.folderId)
                                    .notifier)
                                .deleteFolder(subfolder.id);
                            _showPremiumSnackBar(context, "Folder deleted");
                          },
                          backgroundColor: colorScheme.error,
                          foregroundColor: colorScheme.onError,
                          icon: Icons.delete_outline,
                        ),
                      ],
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Color(subfolder.color).withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(subfolder.icon,
                            color: Color(subfolder.color), size: 20),
                      ),
                      title: Text(
                        subfolder.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        'Folder',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                      trailing:
                          Icon(Icons.chevron_right, color: colorScheme.outline),
                      onTap: () {
                        context.pushNamed('folder_detail', pathParameters: {
                          'fid': subfolder.id
                        }, extra: {
                          'title': subfolder.title,
                          'color': subfolder.color,
                        });
                      },
                    ),
                  ),
                ),
              )),
          const SizedBox(height: 8),
        ],

        // --- LINKS SECTION ---
        if (links.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
            child: Text("Links",
                style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5)),
          ),
          ...links.asMap().entries.map((entry) {
            final index = entry.key;
            final link = entry.value;
            final isSelected = _selectedIds.contains(link.id);
            return LinkItem(
              link: link,
              isSelected: isSelected,
              isSelectionMode: _isSelectionMode,
              primaryColor: primaryColor,
              isLast: index == links.length - 1,
              onTap: () {
                if (_isSelectionMode) {
                  _toggleSelection(link.id);
                } else {
                  _launchURL(context, link.url);
                }
              },
              onLongPress: () =>
                  _showLinkOptions(context, ref, link, primaryColor),
              onEdit: (l) {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  backgroundColor: theme.colorScheme.surface,
                  builder: (_) => _AddLinkSheet(
                    folderId: widget.folderId,
                    primaryColor: primaryColor,
                    existingLink: l,
                  ),
                );
              },
              onDelete: (l) {
                ref
                    .read(folderDetailControllerProvider(widget.folderId)
                        .notifier)
                    .deleteLink(l.id);
                _showPremiumSnackBar(context, "Link deleted");
              },
            );
          }),
        ],

        const SizedBox(height: 80),
      ],
    );
  }

  /// Tab 2 content: notes displayed as a card grid
  Widget _buildNotesTab(dynamic data, ThemeData theme, ColorScheme colorScheme,
      Color primaryColor) {
    final notes = data.notes as List<NoteModel>;
    final folderTitle = data.folder?.title ??
        widget.initialMetadata?['title'] as String? ??
        'Folder';

    if (notes.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.note_add_rounded,
                  size: 64, color: colorScheme.outline.withValues(alpha: 0.4)),
            ),
            const SizedBox(height: 24),
            Text('No notes yet',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colorScheme.outline,
                  fontWeight: FontWeight.bold,
                )),
            const SizedBox(height: 8),
            Text('Tap the + button to create a note',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.outline.withValues(alpha: 0.6),
                )),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.72,
      ),
      itemCount: notes.length,
      itemBuilder: (context, index) {
        final note = notes[index];
        final priority = NotePriority.fromValue(note.priority);
        final pColor = priority.resolveColor(theme.brightness);

        return GestureDetector(
          onTap: () {
            context.pushNamed('note_editor', pathParameters: {
              'fid': widget.folderId,
              'noteId': note.id,
            }, extra: {
              'note': note,
              'folderName': folderTitle,
            });
          },
          onLongPress: () => _showNoteOptions(context, note, primaryColor),
          child: Container(
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colorScheme.outline.withValues(alpha: 0.08),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header: date + priority
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatNoteDate(note.updatedAt),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: pColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          priority.code,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: pColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Title
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: Text(
                    note.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),

                // Content preview
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                    child: Text(
                      note.content.isEmpty ? 'Empty note' : note.content,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),

                // Tags
                if (note.tags.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: note.tags
                          .take(2)
                          .map((tag) => Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: colorScheme.primaryContainer
                                      .withValues(alpha: 0.6),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  tag,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: colorScheme.onPrimaryContainer,
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
                  )
                else
                  const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatNoteDate(DateTime date) {
    final months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC'
    ];
    return '${date.day} ${months[date.month - 1]}';
  }

  void _showNoteOptions(
      BuildContext context, NoteModel note, Color primaryColor) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: colorScheme.surface,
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
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.note_rounded,
                          color: primaryColor, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        note.title,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.edit_outlined, color: colorScheme.primary),
                title: const Text('Edit Note'),
                onTap: () {
                  Navigator.pop(ctx);
                  context.pushNamed('note_editor', pathParameters: {
                    'fid': widget.folderId,
                    'noteId': note.id,
                  }, extra: {
                    'note': note,
                    'folderName': widget.folder?.title ??
                        widget.initialMetadata?['title'] as String? ??
                        'Folder',
                  });
                },
              ),
              ListTile(
                leading: Icon(Icons.delete_outline_rounded,
                    color: colorScheme.error),
                title: Text('Delete Note',
                    style: TextStyle(color: colorScheme.error)),
                onTap: () {
                  Navigator.pop(ctx);
                  ref
                      .read(folderDetailControllerProvider(widget.folderId)
                          .notifier)
                      .deleteNote(note.id);
                  _showPremiumSnackBar(context, "Note deleted");
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _launchURL(BuildContext context, String urlString) async {
    String finalUrl = urlString.trim();
    if (!finalUrl.startsWith('http')) finalUrl = 'https://$finalUrl';
    final uri = Uri.tryParse(finalUrl);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) _showPremiumSnackBar(context, "Invalid URL");
    }
  }
}

/// Delegate for the pinned TabBar in NestedScrollView.
class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color backgroundColor;

  _TabBarDelegate({required this.tabBar, required this.backgroundColor});

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(
          bottom: BorderSide(
            color: colorScheme.outline.withValues(alpha: 0.08),
            width: 0.5,
          ),
        ),
      ),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_TabBarDelegate oldDelegate) {
    return tabBar != oldDelegate.tabBar ||
        backgroundColor != oldDelegate.backgroundColor;
  }
}

class LinkItem extends ConsumerWidget {
  final LinkModel link;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Widget? trailing;
  final bool isSelected;
  final bool isSelectionMode;
  final Color? primaryColor;
  final bool isLast;
  final Function(LinkModel)? onEdit;
  final Function(LinkModel)? onDelete;

  const LinkItem({
    super.key,
    required this.link,
    required this.onTap,
    this.onLongPress,
    this.trailing,
    this.isSelected = false,
    this.isSelectionMode = false,
    this.primaryColor,
    this.isLast = false,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final effectivePrimaryColor = primaryColor ?? colorScheme.primary;

    Widget content = Column(
      children: [
        ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          tileColor: isSelected
              ? colorScheme.primaryContainer.withValues(alpha: 0.5)
              : null,
          leading: (link.imageUrl != null && link.imageUrl!.isNotEmpty)
              ? Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    image: DecorationImage(
                      image: NetworkImage(link.imageUrl!),
                      fit: BoxFit.cover,
                    ),
                  ),
                )
              : (isSelected
                  ? Icon(Icons.check_circle, color: effectivePrimaryColor)
                  : Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.link,
                          color: effectivePrimaryColor, size: 24),
                    )),
          title: Text(
            link.title,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      link.domain ?? link.url,
                      style:
                          TextStyle(color: colorScheme.outline, fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    timeago.format(link.createdAt, allowFromNow: true),
                    style: TextStyle(color: colorScheme.outline, fontSize: 11),
                  ),
                ],
              ),
              if (link.tags.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: link.tags
                      .map((tag) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color:
                                  effectivePrimaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: effectivePrimaryColor.withValues(
                                    alpha: 0.2),
                                width: 0.5,
                              ),
                            ),
                            child: Text(
                              '#$tag',
                              style: TextStyle(
                                color: effectivePrimaryColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ))
                      .toList(),
                ),
              ],
            ],
          ),
          trailing: trailing ??
              (onEdit != null || onDelete != null
                  ? IconButton(
                      icon: const Icon(Icons.more_vert, size: 20),
                      onPressed: onLongPress,
                    )
                  : const Icon(Icons.chevron_right, size: 20)),
          onTap: onTap,
          onLongPress: onLongPress,
        ),
        if (!isLast)
          Divider(
            height: 1,
            indent: 76,
            endIndent: 20,
            color: colorScheme.outline.withValues(alpha: 0.1),
          ),
      ],
    );

    if (!isSelectionMode && (onEdit != null || onDelete != null)) {
      return Slidable(
        key: ValueKey(link.id),
        endActionPane: ActionPane(
          motion: const ScrollMotion(),
          extentRatio: 0.35,
          children: [
            if (onEdit != null)
              SlidableAction(
                onPressed: (_) => onEdit!(link),
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                icon: Icons.edit_outlined,
              ),
            if (onDelete != null)
              SlidableAction(
                onPressed: (_) => onDelete!(link),
                backgroundColor: colorScheme.error,
                foregroundColor: colorScheme.onError,
                icon: Icons.delete_outline,
              ),
          ],
        ),
        child: content,
      );
    }

    return content;
  }
}

// ═══════════════════════════════════════════
//  Subfolder Creation Sheet
// ═══════════════════════════════════════════
class _SubfolderSheet extends ConsumerStatefulWidget {
  final String folderId;
  final Color primaryColor;

  const _SubfolderSheet({required this.folderId, required this.primaryColor});

  @override
  ConsumerState<_SubfolderSheet> createState() => _SubfolderSheetState();
}

class _SubfolderSheetState extends ConsumerState<_SubfolderSheet> {
  late TextEditingController _controller;
  late Color _selectedColor;
  late int _selectedIconCode;

  static const List<Color> _palette = [
    Color(0xFF6C63FF),
    Color(0xFF1A73E8),
    Color(0xFF0B8043),
    Color(0xFF137333),
    Color(0xFFE37400),
    Color(0xFFD93025),
    Color(0xFFC5221F),
    Color(0xFF8430CE),
    Color(0xFFE91E63),
    Color(0xFF009688),
    Color(0xFF00BCD4),
    Color(0xFFFFA000),
    Color(0xFF795548),
    Color(0xFF607D8B),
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
    _controller = TextEditingController();
    _selectedColor = widget.primaryColor;
    _selectedIconCode = Icons.folder_rounded.codePoint;
  }

  void _submit() {
    if (_controller.text.isNotEmpty) {
      ref
          .read(folderDetailControllerProvider(widget.folderId).notifier)
          .addSubfolder(
            title: _controller.text,
            color: _selectedColor.toARGB32(),
            icon: IconData(_selectedIconCode, fontFamily: 'MaterialIcons'),
          );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: EdgeInsets.only(
          left: 24, right: 24, top: 12, bottom: bottomPadding + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              "New Folder",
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
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                "Create Folder",
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════
//  Add/Edit Link Sheet (preserved from original)
// ═══════════════════════════════════════════
class _AddLinkSheet extends ConsumerStatefulWidget {
  final String folderId;
  final Color primaryColor;
  final LinkModel? existingLink;

  const _AddLinkSheet({
    required this.folderId,
    required this.primaryColor,
    this.existingLink,
  });

  @override
  ConsumerState<_AddLinkSheet> createState() => _AddLinkSheetState();
}

class _AddLinkSheetState extends ConsumerState<_AddLinkSheet> {
  late TextEditingController _titleController;
  late TextEditingController _urlController;
  late TextEditingController _descController;
  late TextEditingController _tagsController;
  late TextEditingController _imageUrlController;
  final FocusNode _urlFocusNode = FocusNode();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final link = widget.existingLink;
    _titleController = TextEditingController(text: link?.title ?? '');
    _urlController = TextEditingController(text: link?.url ?? '');
    _descController = TextEditingController(text: link?.description ?? '');
    _tagsController = TextEditingController(text: link?.tags.join(', ') ?? '');
    _imageUrlController = TextEditingController(text: link?.imageUrl ?? '');
    _urlFocusNode.addListener(_onUrlFocusChange);
  }

  @override
  void dispose() {
    _urlFocusNode.removeListener(_onUrlFocusChange);
    _urlFocusNode.dispose();
    _titleController.dispose();
    _urlController.dispose();
    _descController.dispose();
    _tagsController.dispose();
    _imageUrlController.dispose();
    super.dispose();
  }

  void _onUrlFocusChange() {
    if (!_urlFocusNode.hasFocus && _urlController.text.isNotEmpty) {
      if (_titleController.text.isEmpty) {
        _fetchTitle(_urlController.text);
      }
    }
  }

  Future<void> _fetchTitle(String url) async {
    if (!mounted) return;
    final title = await MetadataService().fetchTitle(url);
    if (mounted && title != null && _titleController.text.isEmpty) {
      setState(() {
        _titleController.text = title;
      });
    }
  }

  Future<void> _submit() async {
    if (_titleController.text.isEmpty || _urlController.text.isEmpty) return;
    setState(() => _isLoading = true);
    final List<String> tags = _tagsController.text.isEmpty
        ? []
        : _tagsController.text.split(',').map((e) => e.trim()).toList();
    final notifier =
        ref.read(folderDetailControllerProvider(widget.folderId).notifier);

    // Extract domain from URL if possible
    String? domain;
    try {
      final uri = Uri.parse(_urlController.text.trim());
      if (uri.host.isNotEmpty) domain = uri.host;
    } catch (_) {}

    if (widget.existingLink != null) {
      await notifier.editLink(
        widget.existingLink!,
        title: _titleController.text,
        url: _urlController.text,
        description: _descController.text,
        tags: tags,
        imageUrl: _imageUrlController.text.trim(),
        domain: domain,
      );
    } else {
      await notifier.addLink(
        title: _titleController.text,
        url: _urlController.text,
        description: _descController.text,
        tags: tags,
        imageUrl: _imageUrlController.text.trim(),
        domain: domain,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, bottomPadding + 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 20),
              _buildTextField('Title', Icons.title, _titleController),
              const SizedBox(height: 10),
              _buildTextField('URL', Icons.link, _urlController,
                  focusNode: _urlFocusNode),
              const SizedBox(height: 10),
              _buildTextField(
                  'Image URL (Optional)', Icons.image, _imageUrlController),
              const SizedBox(height: 10),
              _buildTextField(
                  'Description', Icons.description, _descController),
              const SizedBox(height: 10),
              _buildTextField('Tags', Icons.tag, _tagsController),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _isLoading ? null : _submit,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  backgroundColor: widget.primaryColor,
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : Text(widget.existingLink != null ? 'Update' : 'Add Link'),
              ),
            ],
          ),
        ));
  }

  Widget _buildTextField(
      String label, IconData icon, TextEditingController controller,
      {FocusNode? focusNode}) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }
}
