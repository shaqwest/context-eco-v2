import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../domain/folder_model.dart';
import '../domain/link_model.dart';

part 'hive_dashboard_repository.g.dart';

class HiveDashboardRepository {
  final Box<FolderModel> _folderBox;
  final Box<LinkModel> _linkBox;

  HiveDashboardRepository(this._folderBox, this._linkBox);

  // --- AUTO-GENESIS: Ensure Inbox Exists ---
  Future<void> ensureInboxExists() async {
    if (!_folderBox.containsKey(FolderModel.inboxId)) {
      final inbox = FolderModel(
        id: FolderModel.inboxId,
        title: 'Inbox',
        iconCodePoint: Icons.inbox.codePoint,
        color: 0xFF2196F3, // System Blue
        itemsCount: 0,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        description: 'Default landing for new links',
      );
      await _folderBox.put(FolderModel.inboxId, inbox);
    }
  }

  // --- READ (Active Only) ---
  List<FolderModel> getFolders() {
    return _folderBox.values.where((f) => f.deletedAt == null).toList();
  }

  List<LinkModel> getAllActiveLinks() {
    return _linkBox.values.where((l) => l.deletedAt == null).toList();
  }

  List<LinkModel> getLinks(String folderId) {
    return _linkBox.values
        .where((l) => l.folderId == folderId && l.deletedAt == null)
        .toList();
  }

  // --- READ (Trash Only) ---
  List<dynamic> getTrashedItems() {
    final deletedFolders =
        _folderBox.values.where((f) => f.deletedAt != null).toList();
    final deletedLinks =
        _linkBox.values.where((l) => l.deletedAt != null).toList();

    final allTrash = [...deletedFolders, ...deletedLinks];

    allTrash.sort((a, b) {
      final da = (a as dynamic).deletedAt as DateTime?;
      final db = (b as dynamic).deletedAt as DateTime?;
      if (da == null || db == null) return 0;
      return db.compareTo(da);
    });

    return allTrash;
  }

  // --- WRITE ---
  Future<void> addFolder(FolderModel folder) async {
    await _folderBox.put(folder.id, folder);
  }

  Future<void> addLink(LinkModel link) async {
    await _linkBox.put(link.id, link);
    _updateFolderCount(link.folderId);
  }

  Future<void> updateFolder(FolderModel folder) async {
    await _folderBox.put(folder.id, folder);
  }

  // --- ACTIONS ---
  Future<void> deleteFolder(String folderId) async {
    await softDeleteFolder(folderId);
  }

  Future<void> softDeleteFolder(String folderId) async {
    final folder = _folderBox.get(folderId);
    if (folder != null) {
      await _folderBox.put(
          folderId, folder.copyWith(deletedAt: DateTime.now()));
      final links =
          _linkBox.values.where((l) => l.folderId == folderId).toList();
      for (var link in links) {
        await _linkBox.put(link.id, link.copyWith(deletedAt: DateTime.now()));
      }
    }
  }

  Future<void> softDeleteLink(String linkId) async {
    final link = _linkBox.get(linkId);
    if (link != null) {
      await _linkBox.put(linkId, link.copyWith(deletedAt: DateTime.now()));
      _updateFolderCount(link.folderId);
    }
  }

  Future<void> restoreItem(dynamic item) async {
    if (item is FolderModel) {
      await _folderBox.put(item.id, item.copyWith(deletedAt: null));
      final links =
          _linkBox.values.where((l) => l.folderId == item.id).toList();
      for (var link in links) {
        await _linkBox.put(link.id, link.copyWith(deletedAt: null));
      }
    } else if (item is LinkModel) {
      await _linkBox.put(item.id, item.copyWith(deletedAt: null));
      _updateFolderCount(item.folderId);
    }
  }

  Future<void> hardDeleteItem(dynamic item) async {
    if (item is FolderModel) {
      final linksToDelete = _linkBox.values
          .where((link) => link.folderId == item.id)
          .map((link) => link.id)
          .toList();
      await _linkBox.deleteAll(linksToDelete);
      await _folderBox.delete(item.id);
    } else if (item is LinkModel) {
      await _linkBox.delete(item.id);
      _updateFolderCount(item.folderId);
    }
  }

  Future<void> moveLink(String linkId, String newParentId) async {
    final link = _linkBox.get(linkId);
    if (link != null) {
      final oldParentId = link.folderId;
      final updatedLink =
          link.copyWith(folderId: newParentId, updatedAt: DateTime.now());
      await _linkBox.put(linkId, updatedLink);
      await _updateFolderCount(oldParentId);
      await _updateFolderCount(newParentId);
    }
  }

  Future<void> _updateFolderCount(String folderId) async {
    final folder = _folderBox.get(folderId);
    if (folder != null) {
      final count = _linkBox.values
          .where((l) => l.folderId == folderId && l.deletedAt == null)
          .length;
      await _folderBox.put(folderId, folder.copyWith(itemsCount: count));
    }
  }
}

@riverpod
HiveDashboardRepository dashboardRepository(DashboardRepositoryRef ref) {
  return HiveDashboardRepository(
    Hive.box<FolderModel>('folders'),
    Hive.box<LinkModel>('links'),
  );
}
