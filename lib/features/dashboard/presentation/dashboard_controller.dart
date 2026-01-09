import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:context_app_v2/features/dashboard/data/hive_dashboard_repository.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';
import 'package:flutter/material.dart';

part 'dashboard_controller.g.dart';

class DashboardState {
  final List<FolderModel> folders;
  final List<LinkModel> allLinks;

  DashboardState({required this.folders, required this.allLinks});
}

@riverpod
class DashboardController extends _$DashboardController {
  @override
  FutureOr<DashboardState> build() async {
    // 1. Ensure Inbox Exists on Boot
    final repository = ref.watch(dashboardRepositoryProvider);
    await repository.ensureInboxExists();

    return _fetchData();
  }

  Future<DashboardState> _fetchData() async {
    final repository = ref.watch(dashboardRepositoryProvider);
    var folders = repository.getFolders();
    final links = repository.getAllActiveLinks();

    // 2. PIN TO TOP LOGIC
    // Sort normally first (e.g. A-Z or Date) - assuming A-Z for now as base
    folders
        .sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

    // Find Inbox
    final inboxIndex = folders.indexWhere((f) => f.isInbox);
    if (inboxIndex != -1) {
      final inbox = folders.removeAt(inboxIndex);
      folders.insert(0, inbox); // Force to Index 0
    }

    return DashboardState(folders: folders, allLinks: links);
  }

  Future<void> addFolder(
      {required String title,
      required int color,
      required IconData icon}) async {
    final repository = ref.read(dashboardRepositoryProvider);
    final newFolder = FolderModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      iconCodePoint: icon.codePoint,
      color: color,
      itemsCount: 0,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      deletedAt: null,
    );
    await repository.addFolder(newFolder);
    state = AsyncValue.data(await _fetchData());
  }

  Future<void> editFolder(FolderModel existingFolder,
      {required String title, required int color}) async {
    final repository = ref.read(dashboardRepositoryProvider);
    final updatedFolder = existingFolder.copyWith(
      title: title,
      color: color,
      updatedAt: DateTime.now(),
    );
    await repository.updateFolder(updatedFolder);
    state = AsyncValue.data(await _fetchData());
  }

  Future<void> deleteFolder(String folderId) async {
    final repository = ref.read(dashboardRepositoryProvider);
    await repository.deleteFolder(folderId);
    state = AsyncValue.data(await _fetchData());
  }

  Future<void> deleteFolders(Set<String> folderIds) async {
    final repository = ref.read(dashboardRepositoryProvider);
    for (var id in folderIds) {
      // Prevent deleting Inbox via batch actions too
      if (id != FolderModel.inboxId) {
        await repository.deleteFolder(id);
      }
    }
    state = AsyncValue.data(await _fetchData());
  }
}
