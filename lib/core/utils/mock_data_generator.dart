import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'dart:math';
import '../../features/dashboard/domain/folder_model.dart';
import '../../features/dashboard/domain/link_model.dart';

class MockDataGenerator {
  static const String boxFolders = 'folders';
  static const String boxLinks = 'links';

  static Future<void> regenerate() async {
    final folderBox = Hive.box<FolderModel>(boxFolders);
    final linkBox = Hive.box<LinkModel>(boxLinks);

    await folderBox.clear();
    await linkBox.clear();

    final now = DateTime.now();
    final random = Random();

    // Helper to generate times like "5 mins ago" or "2 days ago"
    DateTime timeAgo(int hours) =>
        now.subtract(Duration(hours: hours, minutes: random.nextInt(60)));

    final folders = [
      FolderModel(
        id: 'f1',
        title: 'Inbox',
        iconCodePoint: Icons.inbox.codePoint,
        color: 0xFF6C63FF,
        itemsCount: 3,
        description: 'Unsorted links',
        createdAt: timeAgo(240),
        updatedAt: timeAgo(1),
      ),
      FolderModel(
        id: 'f2',
        title: 'Work',
        iconCodePoint: Icons.work.codePoint,
        color: 0xFF00B894,
        itemsCount: 5,
        description: 'Q1 Projects',
        createdAt: timeAgo(240),
        updatedAt: timeAgo(5),
      ),
    ];

    for (var f in folders) {
      await folderBox.put(f.id, f);
    }

    // Links for Inbox (f1)
    final links = [
      LinkModel(
          id: 'l1',
          title: 'Flutter Docs',
          url: 'https://flutter.dev',
          folderId: 'f1',
          createdAt: timeAgo(0),
          updatedAt: timeAgo(0),
          description: 'Official documentation'),
      LinkModel(
          id: 'l2',
          title: 'Pub.dev',
          url: 'https://pub.dev',
          folderId: 'f1',
          createdAt: timeAgo(2),
          updatedAt: timeAgo(2),
          description: 'Packages'),
      LinkModel(
          id: 'l3',
          title: 'Riverpod',
          url: 'https://riverpod.dev',
          folderId: 'f1',
          createdAt: timeAgo(25),
          updatedAt: timeAgo(25),
          description: 'State management'),
    ];

    for (var l in links) {
      await linkBox.put(l.id, l);
    }
  }
}
