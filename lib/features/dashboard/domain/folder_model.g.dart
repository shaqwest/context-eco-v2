// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'folder_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class FolderModelImplAdapter extends TypeAdapter<_$FolderModelImpl> {
  @override
  final int typeId = 0;

  @override
  _$FolderModelImpl read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return _$FolderModelImpl(
      id: fields[0] as String,
      title: fields[1] as String,
      iconCodePoint: fields[2] as int,
      color: fields[3] as int,
      itemsCount: fields[4] as int,
      tags: (fields[5] as List).cast<String>(),
      description: fields[6] as String,
      createdAt: fields[7] as DateTime,
      updatedAt: fields[8] as DateTime,
      deletedAt: fields[9] as DateTime?,
      parentFolderId: fields[10] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, _$FolderModelImpl obj) {
    writer
      ..writeByte(11)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.title)
      ..writeByte(2)
      ..write(obj.iconCodePoint)
      ..writeByte(3)
      ..write(obj.color)
      ..writeByte(4)
      ..write(obj.itemsCount)
      ..writeByte(6)
      ..write(obj.description)
      ..writeByte(7)
      ..write(obj.createdAt)
      ..writeByte(8)
      ..write(obj.updatedAt)
      ..writeByte(9)
      ..write(obj.deletedAt)
      ..writeByte(10)
      ..write(obj.parentFolderId)
      ..writeByte(5)
      ..write(obj.tags);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FolderModelImplAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
