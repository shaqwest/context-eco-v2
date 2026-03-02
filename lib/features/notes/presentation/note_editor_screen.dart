import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:context_app_v2/features/notes/domain/note_model.dart';
import 'package:context_app_v2/features/dashboard/presentation/folder_detail_controller.dart';

/// Full-screen note editor with read/edit mode toggle.
///
/// - Creating a new note → opens in edit mode.
/// - Opening existing note → opens in read mode.
/// - Back button or exit → auto-saves if changes were made.
class NoteEditorScreen extends ConsumerStatefulWidget {
  final String folderId;
  final NoteModel? existingNote;
  final String? folderName;

  const NoteEditorScreen({
    super.key,
    required this.folderId,
    this.existingNote,
    this.folderName,
  });

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  late TextEditingController _titleCtrl;
  late TextEditingController _contentCtrl;
  late TextEditingController _tagInputCtrl;
  late bool _isEditing;
  late int _priority;
  late List<String> _tags;
  bool _isSaving = false;
  bool _hasChanges = false;

  bool get _isNewNote => widget.existingNote == null;

  @override
  void initState() {
    super.initState();
    final note = widget.existingNote;
    _titleCtrl = TextEditingController(text: note?.title ?? '');
    _contentCtrl = TextEditingController(text: note?.content ?? '');
    _tagInputCtrl = TextEditingController();
    _isEditing = _isNewNote; // New notes start in edit mode
    _priority = note?.priority ?? 4; // Default P4 (Trivial)
    _tags = List<String>.from(note?.tags ?? []);

    // Auto-seed tag with folder name for new notes
    if (_isNewNote &&
        widget.folderName != null &&
        widget.folderName!.isNotEmpty) {
      final folderTag = widget.folderName!;
      if (!_tags.contains(folderTag)) {
        _tags.add(folderTag);
      }
    }

    _titleCtrl.addListener(_markChanged);
    _contentCtrl.addListener(_markChanged);
  }

  void _markChanged() {
    if (!_hasChanges) setState(() => _hasChanges = true);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _tagInputCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveNote() async {
    if (_isSaving) return;
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      _showSnackBar('Note title cannot be empty');
      return;
    }

    setState(() => _isSaving = true);

    try {
      final controller =
          ref.read(folderDetailControllerProvider(widget.folderId).notifier);

      if (_isNewNote) {
        await controller.addNote(
          title: title,
          content: _contentCtrl.text,
          tags: _tags,
          priority: _priority,
        );
      } else {
        await controller.editNote(
          widget.existingNote!,
          title: title,
          content: _contentCtrl.text,
          tags: _tags,
          priority: _priority,
        );
      }

      _hasChanges = false;
      if (mounted) {
        _showSnackBar(_isNewNote ? 'Note created' : 'Note saved');
        // If creating, pop back after saving
        if (_isNewNote) {
          Navigator.of(context).pop();
        } else {
          setState(() {
            _isEditing = false;
            _isSaving = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        _showSnackBar('Failed to save note');
      }
    }
  }

  /// Auto-save on back/exit if there are unsaved changes.
  Future<bool> _onWillPop() async {
    if (_hasChanges && _titleCtrl.text.trim().isNotEmpty) {
      await _saveNote();
    }
    return true;
  }

  void _showSnackBar(String message) {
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

  void _addTag(String tag) {
    final trimmed = tag.trim();
    if (trimmed.isNotEmpty && !_tags.contains(trimmed)) {
      setState(() {
        _tags.add(trimmed);
        _hasChanges = true;
      });
      _tagInputCtrl.clear();
    }
  }

  void _removeTag(String tag) {
    setState(() {
      _tags.remove(tag);
      _hasChanges = true;
    });
  }

  void _setPriority(int priority) {
    if (_priority != priority) {
      setState(() {
        _priority = priority;
        _hasChanges = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final currentPriority = NotePriority.fromValue(_priority);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final canPop = await _onWillPop();
        if (canPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new, color: colorScheme.onSurface),
            onPressed: () async {
              final canPop = await _onWillPop();
              if (canPop && context.mounted) {
                Navigator.of(context).pop();
              }
            },
          ),
          title: Text(
            _isNewNote ? 'Create Note' : (_isEditing ? 'Editing' : 'Note'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            if (_isEditing)
              _isSaving
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : TextButton.icon(
                      onPressed: _saveNote,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Save'),
                      style: TextButton.styleFrom(
                        foregroundColor: colorScheme.primary,
                        textStyle: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    )
            else
              TextButton.icon(
                onPressed: () => setState(() => _isEditing = true),
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: const Text('Edit'),
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.primary,
                  textStyle: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            const SizedBox(width: 4),
          ],
        ),
        body: _isEditing
            ? _buildEditMode(theme, colorScheme, currentPriority)
            : _buildReadMode(theme, colorScheme, currentPriority),
      ),
    );
  }

  // ═══════════════════════════════════════════
  //  READ MODE
  // ═══════════════════════════════════════════

  Widget _buildReadMode(
      ThemeData theme, ColorScheme colorScheme, NotePriority currentPriority) {
    final note = widget.existingNote;
    final pColor = currentPriority.resolveColor(theme.brightness);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Text(
            _titleCtrl.text.isEmpty ? 'Untitled Note' : _titleCtrl.text,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          // Metadata section
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                // Last Modified
                if (note != null)
                  _metaRow(
                    theme,
                    colorScheme,
                    icon: Icons.schedule_rounded,
                    label: 'Last modified',
                    value: timeago.format(note.updatedAt),
                  ),
                const SizedBox(height: 12),
                // Priority
                _metaRow(
                  theme,
                  colorScheme,
                  icon: Icons.flag_rounded,
                  label: 'Priority',
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: pColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      currentPriority.displayLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: pColor,
                      ),
                    ),
                  ),
                ),
                if (_tags.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  // Tags
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.label_rounded,
                          size: 18, color: colorScheme.onSurfaceVariant),
                      const SizedBox(width: 10),
                      Text('Tags',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          )),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _tags
                              .map((t) => Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primaryContainer
                                          .withValues(alpha: 0.6),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(t,
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: colorScheme
                                                .onPrimaryContainer)),
                                  ))
                              .toList(),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Content
          if (_contentCtrl.text.isNotEmpty)
            Text(
              _contentCtrl.text,
              style: theme.textTheme.bodyLarge?.copyWith(
                height: 1.7,
                color: colorScheme.onSurface,
              ),
            )
          else
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Column(
                  children: [
                    Icon(Icons.note_outlined,
                        size: 48,
                        color: colorScheme.outline.withValues(alpha: 0.4)),
                    const SizedBox(height: 12),
                    Text('No content yet',
                        style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.outline.withValues(alpha: 0.6))),
                    const SizedBox(height: 8),
                    Text('Tap Edit to add content',
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.outline.withValues(alpha: 0.4))),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _metaRow(
    ThemeData theme,
    ColorScheme colorScheme, {
    required IconData icon,
    required String label,
    String? value,
    Widget? child,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Text(label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            )),
        const Spacer(),
        if (child != null)
          child
        else
          Text(value ?? '',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              )),
      ],
    );
  }

  // ═══════════════════════════════════════════
  //  EDIT MODE
  // ═══════════════════════════════════════════

  Widget _buildEditMode(
      ThemeData theme, ColorScheme colorScheme, NotePriority currentPriority) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Edit mode indicator
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(20),
              border:
                  Border.all(color: colorScheme.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.edit_rounded, size: 14, color: colorScheme.primary),
                const SizedBox(width: 6),
                Text('Editing',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.primary)),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Title field
          TextField(
            controller: _titleCtrl,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            decoration: InputDecoration(
              hintText: 'Note title',
              hintStyle: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.outline.withValues(alpha: 0.4),
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 16),

          // Priority picker
          Text('Priority',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              )),
          const SizedBox(height: 8),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: NotePriority.values.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final p = NotePriority.values[index];
                final isSelected = p.value == _priority;
                final pColor = p.resolveColor(theme.brightness);
                return GestureDetector(
                  onTap: () => _setPriority(p.value),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? pColor.withValues(alpha: 0.2)
                          : colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? pColor.withValues(alpha: 0.5)
                            : colorScheme.outline.withValues(alpha: 0.15),
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.flag_rounded,
                            size: 14,
                            color: isSelected
                                ? pColor
                                : colorScheme.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Text(
                          '${p.code} ${p.label}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected
                                ? pColor
                                : colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),

          // Tags editor
          Text('Tags',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              )),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ..._tags.map((t) => Chip(
                    label: Text(t, style: const TextStyle(fontSize: 12)),
                    deleteIcon: const Icon(Icons.close, size: 16),
                    onDeleted: () => _removeTag(t),
                    backgroundColor:
                        colorScheme.primaryContainer.withValues(alpha: 0.5),
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  )),
              SizedBox(
                width: 120,
                child: TextField(
                  controller: _tagInputCtrl,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Add tag...',
                    hintStyle: TextStyle(
                        fontSize: 13,
                        color: colorScheme.outline.withValues(alpha: 0.5)),
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  onSubmitted: _addTag,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),
          Divider(color: colorScheme.outline.withValues(alpha: 0.15)),
          const SizedBox(height: 16),

          // Content field
          TextField(
            controller: _contentCtrl,
            maxLines: null,
            minLines: 12,
            style: theme.textTheme.bodyLarge?.copyWith(
              height: 1.7,
              color: colorScheme.onSurface,
            ),
            decoration: InputDecoration(
              hintText: 'Write your note here...',
              hintStyle: theme.textTheme.bodyLarge?.copyWith(
                height: 1.7,
                color: colorScheme.outline.withValues(alpha: 0.4),
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
            textCapitalization: TextCapitalization.sentences,
          ),
        ],
      ),
    );
  }
}
