import 'dart:async';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:context_app_v2/features/dashboard/data/dashboard_repository.dart';

part 'recent_controller.g.dart';

@riverpod
class RecentController extends _$RecentController {
  @override
  FutureOr<List<dynamic>> build() async {
    return _fetch();
  }

  Future<List<dynamic>> _fetch() async {
    final repo = ref.read(dashboardRepositoryProvider);
    return repo.getRecentItems(limit: 50);
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetch());
  }
}
