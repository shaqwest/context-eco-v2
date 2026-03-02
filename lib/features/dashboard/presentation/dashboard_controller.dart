import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:context_app_v2/features/dashboard/data/dashboard_repository.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';
import 'package:context_app_v2/features/notes/domain/note_model.dart';

// --- STATE MODEL ---
class DashboardData {
  final List<FolderModel> folders;
  final List<LinkModel> allLinks;
  final List<NoteModel> allNotes;

  DashboardData({
    required this.folders,
    required this.allLinks,
    required this.allNotes,
  });
}

// --- STREAMS ---
final foldersStreamProvider =
    StreamProvider.autoDispose<List<FolderModel>>((ref) {
  return ref.watch(dashboardRepositoryProvider).watchFolders();
});

final linksStreamProvider = StreamProvider.autoDispose<List<LinkModel>>((ref) {
  return ref.watch(dashboardRepositoryProvider).watchLinks();
});

final notesStreamProvider = StreamProvider.autoDispose<List<NoteModel>>((ref) {
  return ref.watch(dashboardRepositoryProvider).watchNotes();
});

final dashboardControllerProvider =
    AsyncNotifierProvider.autoDispose<DashboardController, DashboardData>(
  () => DashboardController(),
);

// --- CONTROLLER ---
class DashboardController extends AutoDisposeAsyncNotifier<DashboardData> {
  @override
  FutureOr<DashboardData> build() async {
    final foldersAsync = ref.watch(foldersStreamProvider);
    final linksAsync = ref.watch(linksStreamProvider);
    final notesAsync = ref.watch(notesStreamProvider);

    if (foldersAsync.isLoading ||
        linksAsync.isLoading ||
        notesAsync.isLoading) {
      // Return previous data if available during reload
      return state.value ??
          DashboardData(folders: [], allLinks: [], allNotes: []);
    }

    var folders = foldersAsync.value ?? [];
    final links = linksAsync.value ?? [];
    final notes = notesAsync.value ?? [];

    // VIP Sorting: Inbox First
    folders = List.of(folders);
    folders.sort((a, b) {
      if (a.id == 'inbox') return -1;
      if (b.id == 'inbox') return 1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });

    return DashboardData(folders: folders, allLinks: links, allNotes: notes);
  }

  // --- ACTIONS ---

  Future<void> addFolder({
    required String title,
    required int color,
    required IconData icon,
    String? parentFolderId,
  }) async {
    final repository = ref.read(dashboardRepositoryProvider);
    state = const AsyncValue.loading();
    try {
      await repository.createFolder(
          title: title,
          color: color,
          iconCodePoint: icon.codePoint,
          parentFolderId: parentFolderId);
      ref.invalidateSelf();
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> editFolder(FolderModel folder,
      {required String title, required int color, int? iconCodePoint}) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.updateFolder(folder.id,
        title: title, color: color, iconCodePoint: iconCodePoint);
    ref.invalidateSelf();
  }

  Future<void> deleteFolder(String folderId) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.deleteFolder(folderId);
    ref.invalidateSelf();
  }

  Future<void> deleteFolders(Set<String> folderIds) async {
    final repository = ref.read(dashboardRepositoryProvider);
    for (final id in folderIds) {
      await repository.deleteFolder(id);
    }
    ref.invalidateSelf();
  }

  Future<void> addLink({
    required String title,
    required String url,
    required String folderId,
    String? description,
    List<String>? tags,
    String? imageUrl,
    String? domain,
  }) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.createLink(
      title: title,
      url: url,
      folderId: folderId,
      description: description,
      tags: tags,
      imageUrl: imageUrl,
      domain: domain,
    );
    ref.invalidateSelf();
  }

  // NEW METHOD: Update Link
  Future<void> updateLink({
    required String linkId,
    String? title,
    String? url,
    String? description,
    List<String>? tags,
    String? folderId,
    String? imageUrl,
    String? domain,
  }) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.updateLink(
      linkId: linkId,
      title: title,
      url: url,
      description: description,
      tags: tags,
      folderId: folderId,
      imageUrl: imageUrl,
      domain: domain,
    );
    ref.invalidateSelf();
  }

  // --- NOTE ACTIONS ---

  Future<void> addNote({
    required String title,
    required String folderId,
    String content = '',
    List<String>? tags,
    int priority = 4,
  }) async {
    final repository = ref.read(dashboardRepositoryProvider);
    final now = DateTime.now();
    final noteId = now.millisecondsSinceEpoch.toString();
    final note = NoteModel(
      id: noteId,
      title: title,
      content: content,
      folderId: folderId,
      tags: tags ?? [],
      priority: priority,
      createdAt: now,
      updatedAt: now,
    );
    await repository.addNote(note);
    await repository.touchFolder(folderId);
    ref.invalidateSelf();
  }

  Future<void> updateNote({
    required String noteId,
    String? title,
    String? content,
    List<String>? tags,
    int? priority,
    String? folderId,
  }) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.updateNote(
      noteId: noteId,
      title: title,
      content: content,
      tags: tags,
      priority: priority,
      folderId: folderId,
    );
    ref.invalidateSelf();
  }

  Future<void> deleteNote(String noteId) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.softDeleteNote(noteId);
    ref.invalidateSelf();
  }
}
