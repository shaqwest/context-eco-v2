import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'note_model.freezed.dart';

/// Priority levels modeled after Jira.
/// Stored as int (0–4) in Firestore.
enum NotePriority {
  blocker(0, 'Blocker', 'P0', Colors.red),
  high(1, 'High', 'P1', Colors.orange),
  major(2, 'Major', 'P2', Colors.amber),
  minor(3, 'Minor', 'P3', Colors.blue),
  trivial(4, 'Trivial', 'P4', Colors.grey);

  final int value;
  final String label;
  final String code;
  final Color color;

  const NotePriority(this.value, this.label, this.code, this.color);

  static NotePriority fromValue(int v) => NotePriority.values
      .firstWhere((e) => e.value == v, orElse: () => NotePriority.trivial);

  /// Display string, e.g. "P1 — High"
  String get displayLabel => '$code — $label';
}

@freezed
class NoteModel with _$NoteModel {
  const NoteModel._();

  const factory NoteModel({
    required String id,
    required String title,
    @Default('') String content,
    required String folderId,
    @Default([]) List<String> tags,
    @Default(4) int priority, // 0=Blocker … 4=Trivial
    required DateTime createdAt,
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) = _NoteModel;

  /// Convenience getter for the priority enum.
  NotePriority get notePriority => NotePriority.fromValue(priority);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'folderId': folderId,
      'tags': tags,
      'priority': priority,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'deletedAt': deletedAt?.toIso8601String(),
    };
  }

  factory NoteModel.fromMap(Map<String, dynamic> map) {
    return NoteModel(
      id: map['id'] as String,
      title: map['title'] as String? ?? 'Untitled Note',
      content: map['content'] as String? ?? '',
      folderId: map['folderId'] as String,
      tags: List<String>.from(map['tags'] ?? []),
      priority: (map['priority'] as num?)?.toInt() ?? 4,
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'] as String).toLocal()
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'] as String).toLocal()
          : DateTime.now(),
      deletedAt: map['deletedAt'] != null
          ? DateTime.parse(map['deletedAt'] as String).toLocal()
          : null,
    );
  }
}
