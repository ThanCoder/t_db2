import 'dart:io';
import 'dart:typed_data';

import 'package:t_db2/src/databases/tdb_recored.dart';

class RecordMeta {
  final int id;
  final int offset; // Disk ပေါ်က နေရာ
  final int parentId; // Relation ရှာဖို့
  final int adapterTypeId; // အမျိုးအစား ခွဲဖို့
  final int dataSize;

  RecordMeta({
    required this.id,
    required this.offset,
    required this.parentId,
    required this.adapterTypeId,
    required this.dataSize,
  });

  Future<Uint8List> getData(RandomAccessFile raf) async {
    final dataStartPosition = offset + TDBRecored.headerSize;
    await raf.setPosition(dataStartPosition);
    final data = await raf.read(dataSize);
    return data;
  }

  Future<void> deleteMark(RandomAccessFile raf) async {
    final current = await raf.position();
    try {
      // go first header pos
      await raf.setPosition(offset);

      await raf.writeByte(RecordStatus.deleted.index);
    } catch (e) {
      print('[RecordMeta:deleteMark]: ${e.toString()}');
    }
    //go current pos
    await raf.setPosition(current);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'offset': offset,
      'parentId': parentId,
      'adapterTypeId': adapterTypeId,
      'dataSize': dataSize,
    };
  }

  factory RecordMeta.fromJson(Map<String, dynamic> json) {
    return RecordMeta(
      id: json['id'],
      offset: json['offset'],
      parentId: json['parentId'],
      adapterTypeId: json['adapterTypeId'],
      dataSize: json['dataSize'],
    );
  }

  RecordMeta copyWith({
    int? id,
    int? offset,
    int? parentId,
    int? adapterTypeId,
    int? dataSize,
  }) {
    return RecordMeta(
      id: id ?? this.id,
      offset: offset ?? this.offset,
      parentId: parentId ?? this.parentId,
      adapterTypeId: adapterTypeId ?? this.adapterTypeId,
      dataSize: dataSize ?? this.dataSize,
    );
  }
}

// // Main Index: ID သိတာနဲ့ အကုန်သိမယ်
// Map<int, RecordMeta> masterIndex = {};
