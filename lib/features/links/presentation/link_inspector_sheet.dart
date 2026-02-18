import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';
import 'package:context_app_v2/features/dashboard/presentation/dashboard_controller.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';

class LinkInspectorSheet extends ConsumerStatefulWidget {
  final LinkModel link;

  const LinkInspectorSheet({super.key, required this.link});

  @override
  ConsumerState<LinkInspectorSheet> createState() => _LinkInspectorSheetState();
}

class _LinkInspectorSheetState extends ConsumerState<LinkInspectorSheet> {
  late TextEditingController _titleCtrl;
  late TextEditingController _urlCtrl;
  late TextEditingController _descCtrl;
  late List<String> _tags;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.link.title);
    _urlCtrl = TextEditingController(text: widget.link.url);
    _descCtrl = TextEditingController(text: widget.link.description);
    _tags = List.from(widget.link.tags);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _urlCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      await ref.read(dashboardControllerProvider.notifier).updateLink(
            linkId: widget.link.id,
            title: _titleCtrl.text.trim(),
            url: _urlCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            tags: _tags,
            folderId: widget.link.folderId, // Preserve location
          );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text("Error saving: $e"), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _addTag() async {
    final newTag = await showDialog<String>(
      context: context,
      builder: (context) {
        String tag = '';
        return AlertDialog(
          title: const Text('Add Tag'),
          content: TextField(
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Tag name'),
            onChanged: (val) => tag = val,
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.pop(context, tag),
                child: const Text('Add')),
          ],
        );
      },
    );

    if (newTag != null && newTag.trim().isNotEmpty) {
      setState(() => _tags.add(newTag.trim()));
    }
  }

  Future<void> _launchUrl() async {
    // Basic fix for missing schemes
    String url = widget.link.url.trim();
    if (!url.startsWith('http')) url = 'https://$url';

    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _copyUrl() {
    Clipboard.setData(ClipboardData(text: widget.link.url));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text("URL copied to clipboard"),
          behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Resolve folder name
    final dashboardData = ref.watch(dashboardControllerProvider).valueOrNull;

    // FIX: Replaced FolderModel.mock with manual instantiation
    final folderName = dashboardData?.folders
            .firstWhere((f) => f.id == widget.link.folderId,
                orElse: () => FolderModel(
                      id: 'unknown',
                      title: 'Unknown',
                      iconCodePoint: Icons.folder.codePoint,
                      color: Colors.grey.toARGB32(),
                      itemsCount: 0,
                      createdAt: DateTime.now(),
                      updatedAt: DateTime.now(),
                      deletedAt: null,
                    ))
            .title ??
        'Unknown Location';

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              // Drag Handle
              const SizedBox(height: 16),
              Container(
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),

              // Content
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  children: [
                    Text("Link Details", style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 24),

                    // Title
                    TextFormField(
                      controller: _titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Title',
                        border: OutlineInputBorder(),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // URL
                    TextFormField(
                      controller: _urlCtrl,
                      minLines: 1,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'URL',
                        border: OutlineInputBorder(),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Description
                    TextFormField(
                      controller: _descCtrl,
                      minLines: 3,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Tags
                    Text("Tags",
                        style: theme.textTheme.labelLarge
                            ?.copyWith(color: colorScheme.primary)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ..._tags.map((tag) => InputChip(
                              label: Text(tag),
                              onDeleted: () =>
                                  setState(() => _tags.remove(tag)),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            )),
                        ActionChip(
                          avatar: const Icon(Icons.add, size: 18),
                          label: const Text('Add'),
                          onPressed: _addTag,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Folder Info
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading:
                          Icon(Icons.folder_open, color: colorScheme.secondary),
                      title: const Text("Location"),
                      subtitle: Text(folderName),
                      trailing: Icon(Icons.arrow_drop_down,
                          color: colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 24),

                    // Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: _launchUrl,
                          icon: const Icon(Icons.open_in_new, size: 18),
                          label: const Text("Open"),
                        ),
                        TextButton.icon(
                          onPressed: _copyUrl,
                          icon: const Icon(Icons.copy, size: 18),
                          label: const Text("Copy"),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _isSaving ? null : _save,
                          child: _isSaving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white))
                              : const Text("Save Changes"),
                        ),
                      ],
                    ),
                    SizedBox(height: MediaQuery.of(context).viewInsets.bottom),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
