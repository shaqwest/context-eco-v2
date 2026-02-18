// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'link_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class LinkModelImplAdapter extends TypeAdapter<_$LinkModelImpl> {
  @override
  final int typeId = 1;

  @override
  _$LinkModelImpl read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return _$LinkModelImpl(
      id: fields[0] as String,
      title: fields[1] as String,
      url: fields[2] as String,
      folderId: fields[3] as String,
      tags: (fields[4] as List).cast<String>(),
      description: fields[5] as String,
      createdAt: fields[6] as DateTime,
      updatedAt: fields[7] as DateTime,
      deletedAt: fields[8] as DateTime?,
      imageUrl: fields[9] as String?,
      domain: fields[10] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, _$LinkModelImpl obj) {
    writer
      ..writeByte(11)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.title)
      ..writeByte(2)
      ..write(obj.url)
      ..writeByte(3)
      ..write(obj.folderId)
      ..writeByte(5)
      ..write(obj.description)
      ..writeByte(6)
      ..write(obj.createdAt)
      ..writeByte(7)
      ..write(obj.updatedAt)
      ..writeByte(8)
      ..write(obj.deletedAt)
      ..writeByte(9)
      ..write(obj.imageUrl)
      ..writeByte(10)
      ..write(obj.domain)
      ..writeByte(4)
      ..write(obj.tags);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LinkModelImplAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
