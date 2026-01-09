import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'theme_controller.g.dart';

@riverpod
class ThemeController extends _$ThemeController {
  static const String _boxName = 'settings';
  static const String _keyTheme = 'theme_mode';

  @override
  ThemeMode build() {
    // 1. Load from Hive
    final box = Hive.box(_boxName);
    final savedTheme = box.get(_keyTheme, defaultValue: 'system');

    // 2. Convert String to ThemeMode
    return _fromString(savedTheme);
  }

  Future<void> setTheme(ThemeMode mode) async {
    final box = Hive.box(_boxName);
    await box.put(_keyTheme, _toString(mode));
    state = mode;
  }

  // Helpers
  String _toString(ThemeMode mode) {
    return mode.toString().split('.').last;
  }

  ThemeMode _fromString(String val) {
    switch (val) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}
