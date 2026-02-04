import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:context_app_v2/features/dashboard/presentation/dashboard_controller.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';

class BulkImportScreen extends ConsumerStatefulWidget {
  final List<String> urls;

  const BulkImportScreen({super.key, required this.urls});

  @override
  ConsumerState<BulkImportScreen> createState() => _BulkImportScreenState();
}

class _BulkImportScreenState extends ConsumerState<BulkImportScreen> {
  late Set<String> _selectedUrls;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedUrls = Set.from(widget.urls);
  }

  void _toggleUrl(String url) {
    setState(() {
      if (_selectedUrls.contains(url)) {
        _selectedUrls.remove(url);
      } else {
        _selectedUrls.add(url);
      }
    });
  }

  void _toggleSelectAll() {
    setState(() {
      if (_selectedUrls.length == widget.urls.length) {
        _selectedUrls.clear();
      } else {
        _selectedUrls = Set.from(widget.urls);
      }
    });
  }

  Future<void> _handleSave() async {
    if (_selectedUrls.isEmpty) return;
    setState(() => _isSaving = true);

    try {
      final notifier = ref.read(dashboardControllerProvider.notifier);
      for (final url in _selectedUrls) {
        await notifier.addLink(
          title: url,
          url: url,
          folderId: FolderModel.inboxId, // Default to Inbox
          description: 'Imported via Share',
          tags: [],
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Saved ${_selectedUrls.length} links to Inbox')),
        );
        context.go('/');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isAllSelected = _selectedUrls.length == widget.urls.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Import Links'),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _toggleSelectAll,
            child: Text(isAllSelected ? 'Deselect All' : 'Select All'),
          ),
        ],
      ),
      body: _isSaving
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: 100),
              itemCount: widget.urls.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final url = widget.urls[index];
                final isSelected = _selectedUrls.contains(url);
                return CheckboxListTile(
                  value: isSelected,
                  activeColor: colorScheme.primary,
                  title:
                      Text(url, maxLines: 2, overflow: TextOverflow.ellipsis),
                  secondary: const Icon(Icons.link),
                  onChanged: (_) => _toggleUrl(url),
                );
              },
            ),
      floatingActionButton: _isSaving || _selectedUrls.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _handleSave,
              icon: const Icon(Icons.save_alt),
              label: Text('Save ${_selectedUrls.length} to Inbox'),
            ),
    );
  }
}
