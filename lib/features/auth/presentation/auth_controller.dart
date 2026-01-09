import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../data/auth_repository.dart';

part 'auth_controller.g.dart';

@riverpod
class AuthController extends _$AuthController {
  @override
  FutureOr<void> build() {
    // No initial state needed
  }

  Future<void> signInWithGoogle() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    });
  }

  Future<void> signOut() async {
    // 1. Set loading state to show spinner (optional)
    state = const AsyncValue.loading();

    try {
      // 2. Just perform the action.
      // We DO NOT update 'state' afterwards because the Router
      // will detect the user change and unmount this widget anyway.
      await ref.read(authRepositoryProvider).signOut();
    } catch (e, stack) {
      // Only set error state if it fails and we are still here
      state = AsyncValue.error(e, stack);
    }
  }
}
