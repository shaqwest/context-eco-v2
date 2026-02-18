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
  late TextEditingController _imageUrlCtrl;
  late List<String> _tags;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.link.title);
    _urlCtrl = TextEditingController(text: widget.link.url);
    _descCtrl = TextEditingController(text: widget.link.description);
    _imageUrlCtrl = TextEditingController(text: widget.link.imageUrl ?? '');
    _tags = List.from(widget.link.tags);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _urlCtrl.dispose();
    _descCtrl.dispose();
    _imageUrlCtrl.dispose();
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
            imageUrl: _imageUrlCtrl.text.trim(),
            tags: _tags,
            folderId: widget.link.folderId,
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
    final tagCtrl = TextEditingController();
    final newTag = await showDialog<String>(
      context: context,
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Add Tag'),
          content: TextField(
            controller: tagCtrl,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Tag name',
              filled: true,
              fillColor:
                  colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: colorScheme.primary, width: 2),
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(context, tagCtrl.text),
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
      SnackBar(
        content: const Text("URL copied to clipboard"),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  InputDecoration _filledInput({
    required String label,
    required IconData icon,
    bool alignTop = false,
    Widget? suffixIcon,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      prefixIcon: Padding(
        padding: EdgeInsets.only(top: alignTop ? 12 : 0),
        child: Icon(icon, size: 20),
      ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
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
      floatingLabelBehavior: FloatingLabelBehavior.always,
      alignLabelWithHint: alignTop,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dashboardData = ref.watch(dashboardControllerProvider).valueOrNull;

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
              const SizedBox(height: 14),
              // Drag handle
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outline.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  children: [
                    // Header
                    Text("Edit Link",
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(folderName,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 20),

                    // --- IMAGE PREVIEW ---
                    AnimatedBuilder(
                      animation: _imageUrlCtrl,
                      builder: (context, _) {
                        final url = _imageUrlCtrl.text.trim();
                        if (url.isEmpty) return const SizedBox.shrink();
                        return Container(
                          height: 160,
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 20),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                            image: DecorationImage(
                              image: NetworkImage(url),
                              fit: BoxFit.cover,
                              onError: (_, __) {},
                            ),
                          ),
                        );
                      },
                    ),

                    // --- FIELDS ---
                    TextFormField(
                      controller: _titleCtrl,
                      decoration:
                          _filledInput(label: 'Title', icon: Icons.title),
                    ),
                    const SizedBox(height: 14),

                    TextFormField(
                      controller: _urlCtrl,
                      decoration: _filledInput(label: 'URL', icon: Icons.link),
                    ),
                    const SizedBox(height: 14),

                    TextFormField(
                      controller: _imageUrlCtrl,
                      decoration: _filledInput(
                          label: 'Image URL', icon: Icons.image_outlined),
                    ),
                    const SizedBox(height: 14),

                    TextFormField(
                      controller: _descCtrl,
                      minLines: 3,
                      maxLines: 5,
                      decoration: _filledInput(
                        label: 'Description',
                        icon: Icons.notes_rounded,
                        alignTop: true,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // --- TAGS ---
                    Text("Tags",
                        style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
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
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            )),
                        ActionChip(
                          avatar: const Icon(Icons.add, size: 16),
                          label: const Text('Add'),
                          onPressed: _addTag,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),

                    // --- QUICK ACTIONS ---
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _launchUrl,
                            icon: const Icon(Icons.open_in_new, size: 18),
                            label: const Text("Open"),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              side: BorderSide(
                                  color: colorScheme.outline
                                      .withValues(alpha: 0.3)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _copyUrl,
                            icon: const Icon(Icons.copy, size: 18),
                            label: const Text("Copy"),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              side: BorderSide(
                                  color: colorScheme.outline
                                      .withValues(alpha: 0.3)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // --- SAVE BUTTON ---
                    SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: _isSaving ? null : _save,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.save_rounded, size: 20),
                        label: Text(
                          _isSaving ? "Saving..." : "Save Changes",
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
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
