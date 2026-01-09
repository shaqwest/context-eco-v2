import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:context_app_v2/features/dashboard/data/hive_dashboard_repository.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
// --- IMPORT DASHBOARD CONTROLLER ---
import 'package:context_app_v2/features/dashboard/presentation/dashboard_controller.dart';

part 'folder_detail_controller.g.dart';

enum LinkSortOption { newest, oldest, az }

@riverpod
class FolderDetailController extends _$FolderDetailController {
  late String _folderId;
  List<LinkModel> _allLinks = [];

  @override
  FutureOr<List<LinkModel>> build(String folderId) async {
    _folderId = folderId;
    _allLinks = await _fetchLinks(folderId);
    return _allLinks;
  }

  Future<List<LinkModel>> _fetchLinks(String folderId) async {
    final repository = ref.watch(dashboardRepositoryProvider);
    final links = repository.getLinks(folderId);
    links.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return links;
  }

  List<FolderModel> getAvailableFolders() {
    final repository = ref.read(dashboardRepositoryProvider);
    return repository.getFolders().where((f) => f.id != _folderId).toList();
  }

  void search(String query) {
    if (query.isEmpty) {
      state = AsyncValue.data(_allLinks);
    } else {
      final filtered = _allLinks
          .where((l) =>
              l.title.toLowerCase().contains(query.toLowerCase()) ||
              l.url.toLowerCase().contains(query.toLowerCase()) ||
              l.tags.any(
                  (tag) => tag.toLowerCase().contains(query.toLowerCase())))
          .toList();
      state = AsyncValue.data(filtered);
    }
  }

  void sort(LinkSortOption option) {
    final currentList = state.value ?? [];
    List<LinkModel> sorted = List.from(currentList);
    switch (option) {
      case LinkSortOption.newest:
        sorted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case LinkSortOption.oldest:
        sorted.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        break;
      case LinkSortOption.az:
        sorted.sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
    }
    state = AsyncValue.data(sorted);
  }

  // --- CRUD OPERATIONS ---

  Future<void> addLink(
      {required String title,
      required String url,
      String description = '',
      List<String> tags = const []}) async {
    final repository = ref.read(dashboardRepositoryProvider);
    final now = DateTime.now();
    final newLink = LinkModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      url: url,
      folderId: _folderId,
      description: description,
      tags: tags,
      createdAt: now,
      updatedAt: now,
      deletedAt: null,
    );
    await repository.addLink(newLink);

    // 1. Refresh Local List
    await _refresh();

    // 2. Refresh Dashboard (Update Counts)
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> editLink(LinkModel existingLink,
      {required String title,
      required String url,
      required String description,
      required List<String> tags}) async {
    final repository = ref.read(dashboardRepositoryProvider);
    final updatedLink = existingLink.copyWith(
        title: title,
        url: url,
        description: description,
        tags: tags,
        updatedAt: DateTime.now());
    await repository.addLink(updatedLink);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> moveLink(LinkModel link, String newParentId) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.moveLink(link.id, newParentId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  // --- DELETE LOGIC ---

  Future<void> deleteLink(String linkId) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.softDeleteLink(linkId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  // --- BATCH ACTIONS ---

  Future<void> deleteLinks(Set<String> linkIds) async {
    final repository = ref.read(dashboardRepositoryProvider);
    for (var id in linkIds) {
      await repository.softDeleteLink(id);
    }

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> moveLinks(Set<String> linkIds, String newParentId) async {
    final repository = ref.read(dashboardRepositoryProvider);
    for (var id in linkIds) {
      await repository.moveLink(id, newParentId);
    }

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> _refresh() async {
    _allLinks = await _fetchLinks(_folderId);
    state = AsyncValue.data(_allLinks);
  }
}
