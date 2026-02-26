import 'dart:async';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:context_app_v2/features/dashboard/data/dashboard_repository.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/features/dashboard/domain/link_model.dart';

part 'recent_controller.g.dart';

@riverpod
class RecentController extends _$RecentController {
  @override
  Stream<List<dynamic>> build() {
    final repo = ref.watch(dashboardRepositoryProvider);
    return repo.watchRecentItems(limit: 50).map((items) {
      // Safety check: Filter out any items that have a deletedAt timestamp
      return items.where((item) {
        if (item is FolderModel) return item.deletedAt == null;
        if (item is LinkModel) return item.deletedAt == null;
        return true;
      }).toList();
    });
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
  }
}
