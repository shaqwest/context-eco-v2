import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
// CRITICAL: Import Firestore Repo
import 'package:context_app_v2/features/dashboard/data/dashboard_repository.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/presentation/dashboard_controller.dart';
import 'package:context_app_v2/features/notes/domain/note_model.dart';

part 'folder_detail_controller.g.dart';

enum LinkSortOption { newest, oldest, az }

/// Combined state for a folder detail view: links + subfolders.
class FolderDetailData {
  final FolderModel? folder;
  final List<LinkModel> links;
  final List<NoteModel> notes;
  final List<FolderModel> subfolders;
  final List<FolderModel> breadcrumbs;

  FolderDetailData({
    this.folder,
    required this.links,
    required this.notes,
    required this.subfolders,
    required this.breadcrumbs,
  });
}

@riverpod
class FolderDetailController extends _$FolderDetailController {
  late String _folderId;
  FolderModel? _currentFolder;
  List<LinkModel> _allLinks = [];
  List<NoteModel> _allNotes = [];
  List<FolderModel> _allSubfolders = [];
  List<FolderModel> _breadcrumbs = [];

  @override
  FutureOr<FolderDetailData> build(String folderId) async {
    _folderId = folderId;
    await _fetchAll(folderId);
    return FolderDetailData(
      folder: _currentFolder,
      links: _allLinks,
      notes: _allNotes,
      subfolders: _allSubfolders,
      breadcrumbs: _breadcrumbs,
    );
  }

  Future<void> _fetchAll(String folderId) async {
    final repository = ref.watch(dashboardRepositoryProvider);

    // Fetch current folder metadata
    final allFolders = await repository.getFolders();
    _currentFolder = allFolders.cast<FolderModel?>().firstWhere(
          (f) => f?.id == folderId,
          orElse: () => null,
        );

    _allLinks = await repository.getLinks(folderId);
    _allLinks.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _allNotes = await repository.getNotes(folderId);
    _allNotes.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _allSubfolders = await repository.getSubfolders(folderId);
    _allSubfolders
        .sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    _breadcrumbs = await repository.getBreadcrumbPath(folderId);
  }

  // Note: This might need AsyncValue in UI if folders aren't cached,
  // but for now we assume they load fast.
  Future<List<FolderModel>> getAvailableFolders() async {
    final repository = ref.read(dashboardRepositoryProvider);
    final folders = await repository.getFolders();
    return folders.where((f) => f.id != _folderId).toList();
  }

  Future<void> search(String query) async {
    if (query.isEmpty) {
      state = AsyncValue.data(FolderDetailData(
        folder: _currentFolder,
        links: _allLinks,
        notes: _allNotes,
        subfolders: _allSubfolders,
        breadcrumbs: _breadcrumbs,
      ));
    } else {
      final q = query.toLowerCase();

      // For recursive search, we fetch ALL descendants
      final repository = ref.read(dashboardRepositoryProvider);
      final recursiveLinks = await repository.getAllLinksRecursive(_folderId);

      final filteredLinks = recursiveLinks
          .where((l) =>
              l.title.toLowerCase().contains(q) ||
              l.url.toLowerCase().contains(q) ||
              l.tags.any((tag) => tag.toLowerCase().contains(q)))
          .toList();

      final filteredNotes = _allNotes
          .where((n) =>
              n.title.toLowerCase().contains(q) ||
              n.content.toLowerCase().contains(q) ||
              n.tags.any((tag) => tag.toLowerCase().contains(q)))
          .toList();

      final filteredFolders = _allSubfolders
          .where((f) => f.title.toLowerCase().contains(q))
          .toList();

      state = AsyncValue.data(FolderDetailData(
        folder: _currentFolder,
        links: filteredLinks,
        notes: filteredNotes,
        subfolders: filteredFolders,
        breadcrumbs: _breadcrumbs,
      ));
    }
  }

  void sort(LinkSortOption option) {
    final currentData = state.value;
    if (currentData == null) return;
    List<LinkModel> sorted = List.from(currentData.links);
    List<NoteModel> sortedNotes = List.from(currentData.notes);
    switch (option) {
      case LinkSortOption.newest:
        sorted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        sortedNotes.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case LinkSortOption.oldest:
        sorted.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        sortedNotes.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        break;
      case LinkSortOption.az:
        sorted.sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        sortedNotes.sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
    }
    state = AsyncValue.data(FolderDetailData(
      folder: _currentFolder,
      links: sorted,
      notes: sortedNotes,
      subfolders: currentData.subfolders,
      breadcrumbs: currentData.breadcrumbs,
    ));
  }

  Future<void> addLink({
    required String title,
    required String url,
    String description = '',
    List<String> tags = const [],
    String? imageUrl,
    String? domain,
  }) async {
    final repository = ref.read(dashboardRepositoryProvider);
    final now = DateTime.now();
    final newLink = LinkModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      url: url,
      folderId: _folderId,
      description: description,
      tags: tags,
      imageUrl: imageUrl,
      domain: domain,
      createdAt: now,
      updatedAt: now,
      deletedAt: null,
    );
    await repository.addLink(newLink);
    await repository.touchFolder(_folderId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> addSubfolder({
    required String title,
    required int color,
    required IconData icon,
  }) async {
    final repository = ref.read(dashboardRepositoryProvider);
    final now = DateTime.now();
    final folderId = DateTime.now().millisecondsSinceEpoch.toString();
    final folder = FolderModel(
      id: folderId,
      title: title,
      iconCodePoint: icon.codePoint,
      color: color.toInt(),
      itemsCount: 0,
      createdAt: now,
      updatedAt: now,
      parentFolderId: _folderId,
    );
    await repository.addFolder(folder);
    await repository.touchFolder(_folderId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> editLink(
    LinkModel existingLink, {
    required String title,
    required String url,
    required String description,
    required List<String> tags,
    String? imageUrl,
    String? domain,
  }) async {
    final repository = ref.read(dashboardRepositoryProvider);
    final updatedLink = existingLink.copyWith(
      title: title,
      url: url,
      description: description,
      tags: tags,
      imageUrl: imageUrl,
      domain: domain,
      updatedAt: DateTime.now(),
    );
    await repository.addLink(updatedLink);
    await repository.touchFolder(_folderId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> moveLink(LinkModel link, String newParentId) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.moveLink(link.id, newParentId);
    // Touch both source and destination folders
    await repository.touchFolder(_folderId);
    await repository.touchFolder(newParentId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> deleteLink(String linkId) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.softDeleteLink(linkId);
    await repository.touchFolder(_folderId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> deleteLinks(Set<String> linkIds) async {
    final repository = ref.read(dashboardRepositoryProvider);
    for (var id in linkIds) {
      await repository.softDeleteLink(id);
    }
    await repository.touchFolder(_folderId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> deleteFolder(String folderId) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.softDeleteFolder(folderId);
    await repository.touchFolder(_folderId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> moveLinks(Set<String> linkIds, String newParentId) async {
    final repository = ref.read(dashboardRepositoryProvider);
    for (var id in linkIds) {
      await repository.moveLink(id, newParentId);
    }
    await repository.touchFolder(_folderId);
    await repository.touchFolder(newParentId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  // --- NOTE ACTIONS ---

  Future<void> addNote({
    required String title,
    String content = '',
    List<String> tags = const [],
    int priority = 4,
  }) async {
    final repository = ref.read(dashboardRepositoryProvider);
    final now = DateTime.now();
    final newNote = NoteModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      content: content,
      folderId: _folderId,
      tags: tags,
      priority: priority,
      createdAt: now,
      updatedAt: now,
    );
    await repository.addNote(newNote);
    await repository.touchFolder(_folderId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> editNote(
    NoteModel existingNote, {
    required String title,
    required String content,
    required List<String> tags,
    required int priority,
  }) async {
    final repository = ref.read(dashboardRepositoryProvider);
    final updatedNote = existingNote.copyWith(
      title: title,
      content: content,
      tags: tags,
      priority: priority,
      updatedAt: DateTime.now(),
    );
    await repository.addNote(updatedNote);
    await repository.touchFolder(_folderId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> deleteNote(String noteId) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.softDeleteNote(noteId);
    await repository.touchFolder(_folderId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> deleteNotes(Set<String> noteIds) async {
    final repository = ref.read(dashboardRepositoryProvider);
    for (var id in noteIds) {
      await repository.softDeleteNote(id);
    }
    await repository.touchFolder(_folderId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> moveNote(NoteModel note, String newParentId) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.moveNote(note.id, newParentId);
    await repository.touchFolder(_folderId);
    await repository.touchFolder(newParentId);

    await _refresh();
    ref.invalidate(dashboardControllerProvider);
  }

  Future<void> _refresh() async {
    await _fetchAll(_folderId);
    state = AsyncValue.data(FolderDetailData(
      folder: _currentFolder,
      links: _allLinks,
      notes: _allNotes,
      subfolders: _allSubfolders,
      breadcrumbs: _breadcrumbs,
    ));
  }
}
