import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';
import 'package:context_app_v2/features/notes/domain/note_model.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(FirebaseFirestore.instance, FirebaseAuth.instance);
});

class DashboardRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  DashboardRepository(this._firestore, this._auth);

  String get _userId => _auth.currentUser?.uid ?? '';

  // --- COLLECTIONS ---
  CollectionReference<Map<String, dynamic>> get _foldersRef =>
      _firestore.collection('users').doc(_userId).collection('v2_folders');

  CollectionReference<Map<String, dynamic>> get _linksRef =>
      _firestore.collection('users').doc(_userId).collection('v2_links');

  CollectionReference<Map<String, dynamic>> get _notesRef =>
      _firestore.collection('users').doc(_userId).collection('v2_notes');

  // --- READ ---

  Future<List<FolderModel>> getFolders() async {
    if (_userId.isEmpty) return [];
    final snapshot = await _foldersRef.where('deletedAt', isNull: true).get();
    return snapshot.docs.map((doc) => FolderModel.fromMap(doc.data())).toList();
  }

  Future<List<LinkModel>> getAllActiveLinks() async {
    if (_userId.isEmpty) return [];
    final snapshot = await _linksRef.where('deletedAt', isNull: true).get();
    return snapshot.docs.map((doc) => LinkModel.fromMap(doc.data())).toList();
  }

  Future<List<LinkModel>> getLinks(String folderId) async {
    if (_userId.isEmpty) return [];
    final snapshot = await _linksRef
        .where('folderId', isEqualTo: folderId)
        .where('deletedAt', isNull: true)
        .get();
    return snapshot.docs.map((doc) => LinkModel.fromMap(doc.data())).toList();
  }

  /// Get direct child folders of a given parent folder.
  Future<List<FolderModel>> getSubfolders(String parentFolderId) async {
    if (_userId.isEmpty) return [];
    final snapshot = await _foldersRef
        .where('parentFolderId', isEqualTo: parentFolderId)
        .where('deletedAt', isNull: true)
        .get();
    return snapshot.docs.map((doc) => FolderModel.fromMap(doc.data())).toList();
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
    if (_userId.isEmpty) return [];
    final folderSnap =
        await _foldersRef.where('deletedAt', isNull: false).get();
    final linkSnap = await _linksRef.where('deletedAt', isNull: false).get();
    final noteSnap = await _notesRef.where('deletedAt', isNull: false).get();

    final folders =
        folderSnap.docs.map((d) => FolderModel.fromMap(d.data())).toList();
    final links =
        linkSnap.docs.map((d) => LinkModel.fromMap(d.data())).toList();
    final notes =
        noteSnap.docs.map((d) => NoteModel.fromMap(d.data())).toList();

    final allTrash = [...folders, ...links, ...notes];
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
    if (_userId.isEmpty) return;
    await _foldersRef.doc(folder.id).set(folder.toMap());
  }

  Future<void> updateFolderData(FolderModel folder) async {
    if (_userId.isEmpty) return;
    await _foldersRef.doc(folder.id).update(folder.toMap());
  }

  /// Bumps only the folder's updatedAt timestamp – used when a link inside changes.
  Future<void> touchFolder(String folderId) async {
    if (_userId.isEmpty) return;
    await _foldersRef.doc(folderId).update({
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> addLink(LinkModel link) async {
    if (_userId.isEmpty) return;
    await _linksRef.doc(link.id).set(link.toMap());
  }

  Future<void> moveLink(String linkId, String newParentId) async {
    if (_userId.isEmpty) return;
    await _linksRef.doc(linkId).update({
      'folderId': newParentId,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  // --- DELETE (Soft) ---

  Future<void> softDeleteFolder(String folderId) async {
    if (_userId.isEmpty) return;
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

    // Soft-delete all notes in this folder
    final notesSnap =
        await _notesRef.where('folderId', isEqualTo: folderId).get();
    final notesBatch = _firestore.batch();
    for (var doc in notesSnap.docs) {
      notesBatch.update(doc.reference, {'deletedAt': now});
    }
    await notesBatch.commit();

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
      // Also soft-delete notes in child folders
      final childNotesSnap =
          await _notesRef.where('folderId', isEqualTo: childId).get();
      final childNotesBatch = _firestore.batch();
      for (var doc in childNotesSnap.docs) {
        childNotesBatch.update(doc.reference, {'deletedAt': now});
      }
      await childNotesBatch.commit();
    }
  }

  Future<void> softDeleteLink(String linkId) async {
    if (_userId.isEmpty) return;
    await _linksRef
        .doc(linkId)
        .update({'deletedAt': DateTime.now().toIso8601String()});
  }

  // --- NOTES ---

  Future<void> addNote(NoteModel note) async {
    if (_userId.isEmpty) return;
    await _notesRef.doc(note.id).set(note.toMap());
  }

  Future<List<NoteModel>> getNotes(String folderId) async {
    if (_userId.isEmpty) return [];
    final snapshot = await _notesRef
        .where('folderId', isEqualTo: folderId)
        .where('deletedAt', isNull: true)
        .get();
    return snapshot.docs.map((doc) => NoteModel.fromMap(doc.data())).toList();
  }

  Future<List<NoteModel>> getAllActiveNotes() async {
    if (_userId.isEmpty) return [];
    final snapshot = await _notesRef.where('deletedAt', isNull: true).get();
    return snapshot.docs.map((doc) => NoteModel.fromMap(doc.data())).toList();
  }

  Future<void> updateNote({
    required String noteId,
    String? title,
    String? content,
    List<String>? tags,
    int? priority,
    String? folderId,
  }) async {
    if (_userId.isEmpty) return;
    final updates = <String, dynamic>{
      'updatedAt': DateTime.now().toIso8601String(),
    };
    if (title != null) updates['title'] = title;
    if (content != null) updates['content'] = content;
    if (tags != null) updates['tags'] = tags;
    if (priority != null) updates['priority'] = priority;
    if (folderId != null) updates['folderId'] = folderId;

    await _notesRef.doc(noteId).update(updates);

    // Activity Bubbling: touch parent folder
    final noteDoc = await _notesRef.doc(noteId).get();
    if (noteDoc.exists) {
      final fid = noteDoc.data()?['folderId'] as String?;
      if (fid != null) await touchFolder(fid);
    }
  }

  Future<void> softDeleteNote(String noteId) async {
    if (_userId.isEmpty) return;
    await _notesRef
        .doc(noteId)
        .update({'deletedAt': DateTime.now().toIso8601String()});
  }

  Future<void> moveNote(String noteId, String newParentId) async {
    if (_userId.isEmpty) return;
    await _notesRef.doc(noteId).update({
      'folderId': newParentId,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  Stream<List<NoteModel>> watchNotes() {
    if (_userId.isEmpty) return Stream.value([]);
    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_notes')
        .where('deletedAt', isNull: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => NoteModel.fromMap(doc.data())).toList());
  }

  // --- RESTORE ---

  Future<void> restoreItem(dynamic item) async {
    if (_userId.isEmpty) return;
    if (item is FolderModel) {
      await _foldersRef.doc(item.id).update({'deletedAt': null});
      final linksSnap =
          await _linksRef.where('folderId', isEqualTo: item.id).get();
      final batch = _firestore.batch();
      for (var doc in linksSnap.docs) {
        batch.update(doc.reference, {'deletedAt': null});
      }
      await batch.commit();
      // Also restore notes in the folder
      final notesSnap =
          await _notesRef.where('folderId', isEqualTo: item.id).get();
      final notesBatch = _firestore.batch();
      for (var doc in notesSnap.docs) {
        notesBatch.update(doc.reference, {'deletedAt': null});
      }
      await notesBatch.commit();
    } else if (item is LinkModel) {
      await _linksRef.doc(item.id).update({'deletedAt': null});
    } else if (item is NoteModel) {
      await _notesRef.doc(item.id).update({'deletedAt': null});
    }
  }

  // --- HARD DELETE ---

  Future<void> hardDeleteItem(dynamic item) async {
    if (_userId.isEmpty) return;
    if (item is FolderModel) {
      final linksSnap =
          await _linksRef.where('folderId', isEqualTo: item.id).get();
      final batch = _firestore.batch();
      for (var doc in linksSnap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      // Also hard-delete notes in the folder
      final notesSnap =
          await _notesRef.where('folderId', isEqualTo: item.id).get();
      final notesBatch = _firestore.batch();
      for (var doc in notesSnap.docs) {
        notesBatch.delete(doc.reference);
      }
      await notesBatch.commit();
      await _foldersRef.doc(item.id).delete();
    } else if (item is LinkModel) {
      await _linksRef.doc(item.id).delete();
    } else if (item is NoteModel) {
      await _notesRef.doc(item.id).delete();
    }
  }

  // Legacy sync methods (renamed/refined but kept for compatibility)
  Future<List<FolderModel>> fetchFolders() async {
    return getFolders();
  }

  Future<List<LinkModel>> fetchLinks() async {
    return getAllActiveLinks();
  }

  Future<void> updateFolder(String folderId,
      {String? title, int? color, int? iconCodePoint}) async {
    if (_userId.isEmpty) return;
    final updates = <String, dynamic>{
      'updatedAt': DateTime.now().toIso8601String(),
    };
    if (title != null) updates['title'] = title;
    if (color != null) updates['color'] = color;
    if (iconCodePoint != null) updates['iconCodePoint'] = iconCodePoint;

    await _foldersRef.doc(folderId).update(updates);
  }

  Future<void> deleteFolder(String folderId) async {
    await softDeleteFolder(folderId);
  }

  Future<void> createFolder({
    required String title,
    required int color,
    required int iconCodePoint,
    String? parentFolderId,
  }) async {
    if (_userId.isEmpty) return;
    final docRef = _foldersRef.doc();
    final folder = FolderModel(
      id: docRef.id,
      title: title,
      iconCodePoint: iconCodePoint,
      color: color,
      itemsCount: 0,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      parentFolderId: parentFolderId,
    );
    await docRef.set(folder.toMap());
  }

  Future<void> createLink({
    required String title,
    required String url,
    required String folderId,
    String? description,
    List<String>? tags,
    String? imageUrl,
    String? domain,
  }) async {
    if (_userId.isEmpty) return;
    final docRef = _linksRef.doc();
    final link = LinkModel(
      id: docRef.id,
      title: title,
      url: url,
      folderId: folderId,
      description: description ?? '',
      tags: tags ?? [],
      imageUrl: imageUrl,
      domain: domain,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await docRef.set(link.toMap());
    await touchFolder(folderId);
  }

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
    if (_userId.isEmpty) return;
    final updates = <String, dynamic>{
      'updatedAt': DateTime.now().toIso8601String(),
    };
    if (title != null) updates['title'] = title;
    if (url != null) updates['url'] = url;
    if (description != null) updates['description'] = description;
    if (tags != null) updates['tags'] = tags;
    if (folderId != null) updates['folderId'] = folderId;
    if (imageUrl != null) updates['imageUrl'] = imageUrl;
    if (domain != null) updates['domain'] = domain;

    await _linksRef.doc(linkId).update(updates);

    // Activity Bubbling: touch parent folder
    final linkDoc = await _linksRef.doc(linkId).get();
    if (linkDoc.exists) {
      final fid = linkDoc.data()?['folderId'] as String?;
      if (fid != null) await touchFolder(fid);
    }
  }
  // --- SYNC ---

  Stream<List<FolderModel>> watchFolders() {
    if (_userId.isEmpty) return Stream.value([]);
    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_folders')
        .where('deletedAt', isNull: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => FolderModel.fromMap(doc.data()))
            .toList());
  }

  Stream<List<LinkModel>> watchLinks() {
    if (_userId.isEmpty) return Stream.value([]);
    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_links')
        .where('deletedAt', isNull: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => LinkModel.fromMap(doc.data())).toList());
  }

  // --- RECENT ---

  Future<List<dynamic>> getRecentItems({int limit = 20}) async {
    if (_userId.isEmpty) return [];

    final foldersSnap = await _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_folders')
        .where('deletedAt', isNull: true)
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .get();

    final linksSnap = await _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_links')
        .where('deletedAt', isNull: true)
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .get();

    final notesSnap = await _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_notes')
        .where('deletedAt', isNull: true)
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .get();

    final folders =
        foldersSnap.docs.map((doc) => FolderModel.fromMap(doc.data())).toList();
    final links =
        linksSnap.docs.map((doc) => LinkModel.fromMap(doc.data())).toList();
    final notes =
        notesSnap.docs.map((doc) => NoteModel.fromMap(doc.data())).toList();

    final combined = [...folders, ...links, ...notes];
    combined.sort((a, b) {
      final dateA = (a is FolderModel)
          ? a.updatedAt
          : (a is LinkModel)
              ? a.updatedAt
              : (a as NoteModel).updatedAt;
      final dateB = (b is FolderModel)
          ? b.updatedAt
          : (b is LinkModel)
              ? b.updatedAt
              : (b as NoteModel).updatedAt;
      return dateB.compareTo(dateA);
    });

    return combined.take(limit).toList();
  }

  Stream<List<dynamic>> watchRecentItems({int limit = 20}) {
    if (_userId.isEmpty) return Stream.value([]);

    final foldersStream = _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_folders')
        .where('deletedAt', isNull: true)
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots();

    final linksStream = _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_links')
        .where('deletedAt', isNull: true)
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots();

    final notesStream = _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_notes')
        .where('deletedAt', isNull: true)
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots();

    late StreamController<List<dynamic>> controller;
    StreamSubscription? fSub;
    StreamSubscription? lSub;
    StreamSubscription? nSub;
    List<FolderModel> lastFolders = [];
    List<LinkModel> lastLinks = [];
    List<NoteModel> lastNotes = [];

    void emit() {
      final combined = [...lastFolders, ...lastLinks, ...lastNotes];
      combined.sort((a, b) {
        final dateA = (a is FolderModel)
            ? a.updatedAt
            : (a is LinkModel)
                ? a.updatedAt
                : (a as NoteModel).updatedAt;
        final dateB = (b is FolderModel)
            ? b.updatedAt
            : (b is LinkModel)
                ? b.updatedAt
                : (b as NoteModel).updatedAt;
        return dateB.compareTo(dateA);
      });
      if (!controller.isClosed) {
        controller.add(combined.take(limit).toList());
      }
    }

    controller = StreamController<List<dynamic>>(
      onListen: () {
        fSub = foldersStream.listen((snap) {
          lastFolders =
              snap.docs.map((doc) => FolderModel.fromMap(doc.data())).toList();
          emit();
        });
        lSub = linksStream.listen((snap) {
          lastLinks =
              snap.docs.map((doc) => LinkModel.fromMap(doc.data())).toList();
          emit();
        });
        nSub = notesStream.listen((snap) {
          lastNotes =
              snap.docs.map((doc) => NoteModel.fromMap(doc.data())).toList();
          emit();
        });
      },
      onCancel: () {
        fSub?.cancel();
        lSub?.cancel();
        nSub?.cancel();
      },
    );

    return controller.stream;
  }
}
