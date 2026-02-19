import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// --- Tag filter ---
final selectedTagsProvider = StateProvider<Set<String>>((ref) => {});

// --- Date filter ---
enum DatePreset {
  anyTime,
  today,
  thisWeek,
  thisMonth,
  olderThan6Months,
  custom
}

final datePresetProvider =
    StateProvider<DatePreset>((ref) => DatePreset.anyTime);
final customDateRangeProvider = StateProvider<DateRange?>((ref) => null);

class DateRange {
  final DateTime start;
  final DateTime end;
  const DateRange(this.start, this.end);
}

/// Compute the effective date range from preset or custom
DateRange? effectiveDateRange(DatePreset preset, DateRange? custom) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  switch (preset) {
    case DatePreset.anyTime:
      return null;
    case DatePreset.today:
      return DateRange(today, now);
    case DatePreset.thisWeek:
      final weekStart = today.subtract(Duration(days: today.weekday % 7));
      return DateRange(weekStart, now);
    case DatePreset.thisMonth:
      return DateRange(DateTime(now.year, now.month, 1), now);
    case DatePreset.olderThan6Months:
      return DateRange(DateTime(2000), now.subtract(const Duration(days: 180)));
    case DatePreset.custom:
      return custom;
  }
}

// --- Recent searches ---
const _recentKey = 'recent_searches';
const _maxRecent = 10;

final recentSearchesProvider =
    StateNotifierProvider<RecentSearchesNotifier, List<String>>((ref) {
  return RecentSearchesNotifier();
});

class RecentSearchesNotifier extends StateNotifier<List<String>> {
  RecentSearchesNotifier() : super([]) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getStringList(_recentKey) ?? [];
  }

  Future<void> add(String query) async {
    if (query.trim().isEmpty) return;
    final q = query.trim();
    final updated =
        [q, ...state.where((s) => s != q)].take(_maxRecent).toList();
    state = updated;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_recentKey, updated);
  }

  Future<void> remove(String query) async {
    state = state.where((s) => s != query).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_recentKey, state);
  }

  Future<void> clear() async {
    state = [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_recentKey);
  }
}
