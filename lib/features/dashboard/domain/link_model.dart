import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:hive/hive.dart';

part 'link_model.freezed.dart';
part 'link_model.g.dart';

@freezed
class LinkModel with _$LinkModel {
  @HiveType(typeId: 1)
  const factory LinkModel({
    @HiveField(0) required String id,
    @HiveField(1) required String title,
    @HiveField(2) required String url,
    @HiveField(3) required String folderId,
    // Metadata
    @HiveField(4) @Default([]) List<String> tags,
    @HiveField(5) @Default('') String description,
    @HiveField(6) required DateTime createdAt,
    @HiveField(7) required DateTime updatedAt,
    // Soft Delete (Nullable)
    @HiveField(8) DateTime? deletedAt,
  }) = _LinkModel;
}
