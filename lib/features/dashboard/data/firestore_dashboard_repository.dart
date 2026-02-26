import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../domain/folder_model.dart';
import '../domain/link_model.dart';

part 'firestore_dashboard_repository.g.dart';

class FirestoreDashboardRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  FirestoreDashboardRepository(this._firestore, this._auth);

  // --- DYNAMIC USER ID ---
  String get _userId {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception("User not authenticated");
    return uid;
  }

  // --- COLLECTIONS ---
  CollectionReference<Map<String, dynamic>> get _foldersRef =>
      _firestore.collection('users').doc(_userId).collection('v2_folders');

  CollectionReference<Map<String, dynamic>> get _linksRef =>
      _firestore.collection('users').doc(_userId).collection('v2_links');

  // --- AUTO-GENESIS ---
  Future<void> ensureInboxExists() async {
    // Check if user is logged in before running this
    if (_auth.currentUser == null) return;

    final docSnap = await _foldersRef.doc(FolderModel.inboxId).get();

    if (!docSnap.exists) {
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
      await _foldersRef.doc(FolderModel.inboxId).set(inbox.toMap());
    }
  }

  // --- READ ---

  Future<List<FolderModel>> getFolders() async {
    final snapshot = await _foldersRef.where('deletedAt', isNull: true).get();
    return snapshot.docs.map((doc) => FolderModel.fromMap(doc.data())).toList();
  }

  Future<List<LinkModel>> getAllActiveLinks() async {
    final snapshot = await _linksRef.where('deletedAt', isNull: true).get();
    return snapshot.docs.map((doc) => LinkModel.fromMap(doc.data())).toList();
  }

  Future<List<LinkModel>> getLinks(String folderId) async {
    final snapshot = await _linksRef
        .where('folderId', isEqualTo: folderId)
        .where('deletedAt', isNull: true)
        .get();
    return snapshot.docs.map((doc) => LinkModel.fromMap(doc.data())).toList();
  }

  /// Get only root-level folders (no parent).
  Future<List<FolderModel>> getRootFolders() async {
    final allFolders = await getFolders();
    return allFolders.where((f) => f.parentFolderId == null).toList();
  }

  /// Get direct child folders of a given parent folder.
  Future<List<FolderModel>> getSubfolders(String parentFolderId) async {
    final allFolders = await getFolders();
    return allFolders.where((f) => f.parentFolderId == parentFolderId).toList();
  }

  /// Recursively collect all descendant folder IDs (children, grandchildren, etc).
  Future<List<String>> getChildFolderIds(String folderId) async {
    final allFolders = await getFolders();
    final result = <String>[];
    void collect(String parentId) {
      for (final f in allFolders) {
        if (f.parentFolderId == parentId) {
          result.add(f.id);
          collect(f.id);
        }
      }
    }

    collect(folderId);
    return result;
  }

  /// Get all links in a folder AND all its descendant folders (for recursive search).
  Future<List<LinkModel>> getAllLinksRecursive(String folderId) async {
    final folderIds = [folderId, ...await getChildFolderIds(folderId)];
    final allLinks = await getAllActiveLinks();
    return allLinks.where((l) => folderIds.contains(l.folderId)).toList();
  }

  /// Build the breadcrumb path for a folder (list of ancestors from root to this folder).
  Future<List<FolderModel>> getBreadcrumbPath(String folderId) async {
    final allFolders = await getFolders();
    final folderMap = {for (final f in allFolders) f.id: f};
    final path = <FolderModel>[];
    String? currentId = folderId;
    while (currentId != null && folderMap.containsKey(currentId)) {
      path.insert(0, folderMap[currentId]!);
      currentId = folderMap[currentId]!.parentFolderId;
    }
    return path;
  }

  Future<List<dynamic>> getTrashedItems() async {
    final folderSnap =
        await _foldersRef.where('deletedAt', isNull: false).get();
    final linkSnap = await _linksRef.where('deletedAt', isNull: false).get();

    final folders =
        folderSnap.docs.map((d) => FolderModel.fromMap(d.data())).toList();
    final links =
        linkSnap.docs.map((d) => LinkModel.fromMap(d.data())).toList();

    final allTrash = [...folders, ...links];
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
    await _foldersRef.doc(folder.id).set(folder.toMap());
  }

  Future<void> updateFolder(FolderModel folder) async {
    await _foldersRef.doc(folder.id).update(folder.toMap());
  }

  /// Bumps only the folder's updatedAt timestamp – used when a link inside changes.
  Future<void> touchFolder(String folderId) async {
    await _foldersRef.doc(folderId).update({
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> addLink(LinkModel link) async {
    await _linksRef.doc(link.id).set(link.toMap());
  }

  Future<void> moveLink(String linkId, String newParentId) async {
    await _linksRef.doc(linkId).update({
      'folderId': newParentId,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  // --- DELETE (Soft) ---

  Future<void> deleteFolder(String folderId) async {
    await softDeleteFolder(folderId);
  }

  Future<void> softDeleteFolder(String folderId) async {
    final now = DateTime.now().toIso8601String();
    await _foldersRef.doc(folderId).update({'deletedAt': now});

    // Soft-delete all links in this folder
    final linksSnap =
        await _linksRef.where('folderId', isEqualTo: folderId).get();
    final batch = _firestore.batch();
    for (var doc in linksSnap.docs) {
      batch.update(doc.reference, {'deletedAt': now});
    }
    await batch.commit();

    // Recursively soft-delete child folders
    final childIds = await getChildFolderIds(folderId);
    for (final childId in childIds) {
      await _foldersRef.doc(childId).update({'deletedAt': now});
      final childLinksSnap =
          await _linksRef.where('folderId', isEqualTo: childId).get();
      final childBatch = _firestore.batch();
      for (var doc in childLinksSnap.docs) {
        childBatch.update(doc.reference, {'deletedAt': now});
      }
      await childBatch.commit();
    }
  }

  Future<void> softDeleteLink(String linkId) async {
    await _linksRef
        .doc(linkId)
        .update({'deletedAt': DateTime.now().toIso8601String()});
  }

  // --- RESTORE ---

  Future<void> restoreItem(dynamic item) async {
    if (item is FolderModel) {
      await _foldersRef.doc(item.id).update({'deletedAt': null});
      final linksSnap =
          await _linksRef.where('folderId', isEqualTo: item.id).get();
      final batch = _firestore.batch();
      for (var doc in linksSnap.docs) {
        batch.update(doc.reference, {'deletedAt': null});
      }
      await batch.commit();
    } else if (item is LinkModel) {
      await _linksRef.doc(item.id).update({'deletedAt': null});
    }
  }

  // --- HARD DELETE ---

  Future<void> hardDeleteItem(dynamic item) async {
    if (item is FolderModel) {
      final linksSnap =
          await _linksRef.where('folderId', isEqualTo: item.id).get();
      final batch = _firestore.batch();
      for (var doc in linksSnap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      await _foldersRef.doc(item.id).delete();
    } else if (item is LinkModel) {
      await _linksRef.doc(item.id).delete();
    }
  }
}

@riverpod
FirestoreDashboardRepository dashboardRepository(DashboardRepositoryRef ref) {
  return FirestoreDashboardRepository(
      FirebaseFirestore.instance, FirebaseAuth.instance);
}
