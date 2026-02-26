import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:context_app_v2/features/dashboard/data/dashboard_repository.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';

// --- STATE MODEL ---
class DashboardData {
  final List<FolderModel> folders;
  final List<LinkModel> allLinks;

  DashboardData({required this.folders, required this.allLinks});
}

// --- STREAMS ---
final foldersStreamProvider =
    StreamProvider.autoDispose<List<FolderModel>>((ref) {
  return ref.watch(dashboardRepositoryProvider).watchFolders();
});

final linksStreamProvider = StreamProvider.autoDispose<List<LinkModel>>((ref) {
  return ref.watch(dashboardRepositoryProvider).watchLinks();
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

    if (foldersAsync.isLoading || linksAsync.isLoading) {
      // Return previous data if available during reload
      return state.value ?? DashboardData(folders: [], allLinks: []);
    }

    var folders = foldersAsync.value ?? [];
    final links = linksAsync.value ?? [];

    // VIP Sorting: Inbox First
    folders = List.of(folders);
    folders.sort((a, b) {
      if (a.id == 'inbox') return -1;
      if (b.id == 'inbox') return 1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });

    return DashboardData(folders: folders, allLinks: links);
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
}
