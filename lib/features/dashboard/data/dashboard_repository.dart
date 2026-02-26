import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(FirebaseFirestore.instance, FirebaseAuth.instance);
});

class DashboardRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  DashboardRepository(this._firestore, this._auth);

  String get _userId => _auth.currentUser?.uid ?? '';

  // --- FOLDERS ---

  Future<List<FolderModel>> fetchFolders() async {
    if (_userId.isEmpty) return [];

    final snapshot = await _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_folders')
        .where('deletedAt', isNull: true)
        .get();

    return snapshot.docs.map((doc) => FolderModel.fromMap(doc.data())).toList();
  }

  Future<void> createFolder({
    required String title,
    required int color,
    required int iconCodePoint,
    String? parentFolderId,
  }) async {
    if (_userId.isEmpty) return;

    final docRef = _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_folders')
        .doc();

    final folder = FolderModel(
      id: docRef.id,
      title: title,
      iconCodePoint: iconCodePoint,
      color: color,
      itemsCount: 0,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      deletedAt: null,
      parentFolderId: parentFolderId,
    );

    await docRef.set(folder.toMap());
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

    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_folders')
        .doc(folderId)
        .update(updates);
  }

  Future<void> deleteFolder(String folderId) async {
    if (_userId.isEmpty) return;

    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_folders')
        .doc(folderId)
        .update({
      'deletedAt': DateTime.now().toIso8601String(),
    });
  }

  // --- LINKS ---

  Future<List<LinkModel>> fetchLinks() async {
    if (_userId.isEmpty) return [];

    final snapshot = await _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_links')
        .where('deletedAt', isNull: true)
        .get();

    return snapshot.docs.map((doc) => LinkModel.fromMap(doc.data())).toList();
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

    final docRef = _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_links')
        .doc();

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
      deletedAt: null,
    );

    await docRef.set(link.toMap());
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
    if (_userId.isEmpty) return;

    final updates = <String, dynamic>{
      'updatedAt': DateTime.now().toIso8601String(),
    };
    if (title != null) updates['title'] = title;
    // ...
    if (imageUrl != null) updates['imageUrl'] = imageUrl;
    if (domain != null) updates['domain'] = domain;
    if (url != null) updates['url'] = url;
    if (description != null) updates['description'] = description;
    if (tags != null) updates['tags'] = tags;
    if (folderId != null) updates['folderId'] = folderId;

    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('v2_links')
        .doc(linkId)
        .update(updates);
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
}
