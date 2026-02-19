import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:hive/hive.dart';

part 'link_model.freezed.dart';
part 'link_model.g.dart';

@freezed
class LinkModel with _$LinkModel {
  // Required for custom methods
  const LinkModel._();

  @HiveType(typeId: 1)
  const factory LinkModel({
    @HiveField(0) required String id,
    @HiveField(1) required String title,
    @HiveField(2) required String url,
    @HiveField(3) required String folderId,
    @HiveField(4) @Default([]) List<String> tags,
    @HiveField(5) @Default('') String description,
    @HiveField(6) required DateTime createdAt,
    @HiveField(7) required DateTime updatedAt,
    @HiveField(8) DateTime? deletedAt,
    @HiveField(9) String? imageUrl, // New
    @HiveField(10) String? domain, // New
  }) = _LinkModel;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'url': url,
      'folderId': folderId,
      'tags': tags,
      'description': description,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'deletedAt': deletedAt?.toIso8601String(),
      'imageUrl': imageUrl,
      'domain': domain,
    };
  }

  factory LinkModel.fromMap(Map<String, dynamic> map) {
    return LinkModel(
      id: map['id'] as String,
      title: map['title'] as String,
      url: map['url'] as String,
      folderId: map['folderId'] as String,
      tags: List<String>.from(map['tags'] ?? []),
      description: map['description'] as String? ?? '',
      createdAt: DateTime.parse(map['createdAt'] as String).toLocal(),
      updatedAt: DateTime.parse(map['updatedAt'] as String).toLocal(),
      deletedAt: map['deletedAt'] != null
          ? DateTime.parse(map['deletedAt'] as String).toLocal()
          : null,
      imageUrl: map['imageUrl'] as String?,
      domain: map['domain'] as String?,
    );
  }
}
