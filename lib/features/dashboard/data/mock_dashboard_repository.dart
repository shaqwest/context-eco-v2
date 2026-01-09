import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // Ensure this is imported for Ref
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../domain/folder_model.dart';
import '../domain/link_model.dart';

part 'mock_dashboard_repository.g.dart';

class MockDashboardRepository {
  Future<List<FolderModel>> getFolders() async {
    // Simulate Network Delay
    await Future.delayed(const Duration(seconds: 1));

    final now = DateTime.now();

    // Hardcoded Mock Data with NEW FIELDS
    return [
      FolderModel(
        id: '1',
        title: 'Project Alpha',
        iconCodePoint: Icons.rocket_launch_rounded.codePoint, // FIXED
        color: 0xFF6C63FF, // Purple
        itemsCount: 12,
        createdAt: now, // FIXED
        updatedAt: now, // FIXED
        description: 'Main project files',
        tags: ['work', 'urgent'],
      ),
      FolderModel(
        id: '2',
        title: 'Personal Finance',
        iconCodePoint: Icons.account_balance_wallet_rounded.codePoint, // FIXED
        color: 0xFF00B894, // Green
        itemsCount: 5,
        createdAt: now,
        updatedAt: now,
        description: 'Bank statements and budget',
      ),
      FolderModel(
        id: '3',
        title: 'Reading List',
        iconCodePoint: Icons.book_rounded.codePoint,
        color: 0xFFE17055, // Orange
        itemsCount: 24,
        createdAt: now,
        updatedAt: now,
      ),
      FolderModel(
        id: '4',
        title: 'Design Assets',
        iconCodePoint: Icons.design_services_rounded.codePoint,
        color: 0xFF0984E3, // Blue
        itemsCount: 8,
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }

  Future<List<LinkModel>> getLinks(String folderId) async {
    await Future.delayed(const Duration(milliseconds: 800));
    final now = DateTime.now();

    return List.generate(5, (index) {
      return LinkModel(
        id: 'link_$index',
        title: 'Resource ${index + 1}',
        url: 'https://example.com/resource/$index',
        folderId: folderId,
        createdAt: now.subtract(Duration(days: index)), // FIXED
        updatedAt: now, // FIXED
        description: 'This is a description for resource $index',
        tags: ['tag$index'],
      );
    });
  }
}

@riverpod
MockDashboardRepository dashboardRepository(Ref ref) {
  return MockDashboardRepository();
}
