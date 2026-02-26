import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:hive/hive.dart';

part 'folder_model.freezed.dart';
part 'folder_model.g.dart';

@freezed
class FolderModel with _$FolderModel {
  // Required for custom methods
  const FolderModel._();

  static const String inboxId = 'inbox';

  @HiveType(typeId: 0)
  const factory FolderModel({
    @HiveField(0) required String id,
    @HiveField(1) required String title,
    @HiveField(2) required int iconCodePoint,
    @HiveField(3) required int color,
    @HiveField(4) required int itemsCount,
    @HiveField(5) @Default([]) List<String> tags,
    @HiveField(6) @Default('') String description,
    @HiveField(7) required DateTime createdAt,
    @HiveField(8) required DateTime updatedAt,
    @HiveField(9) DateTime? deletedAt,
    @HiveField(10) String? parentFolderId,
  }) = _FolderModel;

  Color get uiColor => Color(color);
  IconData get icon => IconData(iconCodePoint, fontFamily: 'MaterialIcons');
  bool get isInbox => id == inboxId;
  bool get isRoot => parentFolderId == null;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'iconCodePoint': iconCodePoint,
      'color': color,
      'itemsCount': itemsCount,
      'tags': tags,
      'description': description,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'deletedAt': deletedAt?.toIso8601String(),
      'parentFolderId': parentFolderId,
    };
  }

  factory FolderModel.fromMap(Map<String, dynamic> map) {
    return FolderModel(
      id: map['id'] as String? ??
          'temp_${DateTime.now().millisecondsSinceEpoch}',
      title: map['title'] as String? ?? 'Untitled Folder',
      iconCodePoint: (map['iconCodePoint'] as num?)?.toInt() ?? 58133,
      color: (map['color'] as num?)?.toInt() ?? 0xFFFFC107,
      itemsCount: (map['itemsCount'] as num?)?.toInt() ?? 0,
      tags: List<String>.from(map['tags'] ?? []),
      description: map['description'] as String? ?? '',
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'] as String).toLocal()
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'] as String).toLocal()
          : DateTime.now(),
      deletedAt: map['deletedAt'] != null
          ? DateTime.parse(map['deletedAt'] as String).toLocal()
          : null,
      parentFolderId: map['parentFolderId'] as String?,
    );
  }
}
