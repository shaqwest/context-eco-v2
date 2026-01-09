import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:hive/hive.dart';

part 'folder_model.freezed.dart';
part 'folder_model.g.dart';

@freezed
class FolderModel with _$FolderModel {
  const FolderModel._();

  // --- SYSTEM CONSTANTS ---
  static const String inboxId = 'inbox';

  @HiveType(typeId: 0)
  const factory FolderModel({
    @HiveField(0) required String id,
    @HiveField(1) required String title,
    @HiveField(2) required int iconCodePoint,
    @HiveField(3) required int color,
    @HiveField(4) required int itemsCount,
    // Metadata
    @HiveField(5) @Default([]) List<String> tags,
    @HiveField(6) @Default('') String description,
    @HiveField(7) required DateTime createdAt,
    @HiveField(8) required DateTime updatedAt,
    // Soft Delete
    @HiveField(9) DateTime? deletedAt,
  }) = _FolderModel;

  Color get uiColor => Color(color);
  IconData get icon => IconData(iconCodePoint, fontFamily: 'MaterialIcons');

  // --- HELPER ---
  bool get isInbox => id == inboxId;
}
