import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:t_db2/src/databases/record_meta.dart';
import 'package:t_db2/src/databases/tdb_config.dart';
import 'package:t_db2/src/databases/tdb_header.dart';
import 'package:t_db2/src/databases/tdb_recored.dart';

class IndexedDB {
  late File dbFile;
  late File _dbLockFile;
  late RandomAccessFile _writeRaf;
  late RandomAccessFile readRaf;
  late TDB2Config _config;
  bool _isOpened = false;

  void setConfig(File dbFile, TDB2Config config) {
    this.dbFile = dbFile;
    _dbLockFile = File('${dbFile.path}.lock');
    _config = config;
  }

  late String _magic;
  late int _version;
  int _deletedCount = 0;
  int _deletedSize = 0;
  int _lastIndex = 0;
  final Map<int, RecordMeta> _masterIndex = {};
  final Map<int, List<int>> _childrenOfParent = {};

  int get version => _version;
  String get magic => _magic;
  int get deletedCount => _deletedCount;
  int get deletedSize => _deletedSize;
  int get lastIndex => _lastIndex;
  bool get isOpened => _isOpened;

  Future<void> load() async {
    if (!dbFile.existsSync()) {
      // write header
      await TDB2Header(
        magic: _config.magic,
        version: _config.version,
      ).writeHeader(dbFile);
    }

    readRaf = await dbFile.open(mode: FileMode.read);

    await _buildIndexInDatabase();

    _writeRaf = await dbFile.open(mode: FileMode.append);
    _isOpened = true;
  }

  int generatedId() {
    _lastIndex++;
    return _lastIndex;
  }

  ///
  /// ### Get All RecordMeta
  ///
  List<RecordMeta> getAll({int? parentId}) {
    if (parentId != null) {
      final results = <RecordMeta>[];
      final childList = _childrenOfParent[parentId] ?? [];
      for (var id in childList) {
        final rec = _masterIndex[id];
        if (rec == null) continue;
        results.add(rec);
      }
      return results;
    }
    return _masterIndex.values.toList();
  }

  ///
  /// ### Add Single
  ///
  Future<void> add(TDBRecored record) async {
    final headerStartOffset = await record.write(_writeRaf);

    final meta = RecordMeta(
      id: record.id,
      offset: headerStartOffset,
      parentId: record.parentId,
      adapterTypeId: record.adapterTypeId,
      dataSize: record.data.length,
    );

    // add RAM
    _masterIndex[meta.id] = meta;
    if (meta.id > _lastIndex) _lastIndex = meta.id;
    if (meta.parentId != -1) {
      _childrenOfParent.putIfAbsent(meta.parentId, () => []).add(meta.id);
    }

    // ၅။ OS Buffer ထဲက data တွေကို Disk ပေါ် အကုန်ရောက်အောင် တွန်းပို့
    await _writeRaf.flush();
  }

  ///
  /// ### Update Single
  ///
  Future<void> updateById(int id, TDBRecored record) async {
    final oldMeta = _masterIndex[id];
    if (oldMeta == null) throw Exception('Update ID:`$id` Not Found!.');
    //delete
    await oldMeta.deleteMark(_writeRaf);

    if (_childrenOfParent.containsKey(oldMeta.parentId)) {
      _childrenOfParent[oldMeta.parentId]!.remove(id);
    }
    _deletedCount++;
    _deletedSize += oldMeta.dataSize;

    //append လုပ်ပြီးတော့ offset အသစ်ပြန်ယူမယ်
    final headerStartOffset = await record.write(_writeRaf);

    final updatedMeta = oldMeta.copyWith(
      id: record.id,
      offset: headerStartOffset,
      adapterTypeId: record.adapterTypeId,
      parentId: record.parentId,
      dataSize: record.data.length,
    );

    // Update RAM
    _masterIndex[id] = updatedMeta;
    if (updatedMeta.id > _lastIndex) _lastIndex = updatedMeta.id;
    if (updatedMeta.parentId != -1) {
      _childrenOfParent
          .putIfAbsent(updatedMeta.parentId, () => [])
          .add(updatedMeta.id);
    }
    //ရေးပြီးကြောင်း
    await _writeRaf.flush();
  }

  ///
  /// ### Add Multiple
  ///
  Future<void> addMulti(List<TDBRecored> records) async {
    for (var record in records) {
      final headerStartOffset = await record.write(_writeRaf);
      final meta = RecordMeta(
        id: record.id,
        offset: headerStartOffset,
        parentId: record.parentId,
        adapterTypeId: record.adapterTypeId,
        dataSize: record.data.length,
      );

      // add RAM
      _masterIndex[meta.id] = meta;
      if (meta.id > _lastIndex) _lastIndex = meta.id;
      if (meta.parentId != -1) {
        _childrenOfParent.putIfAbsent(meta.parentId, () => []).add(meta.id);
      }
    }
    // ၅။ OS Buffer ထဲက data တွေကို Disk ပေါ် အကုန်ရောက်အောင် တွန်းပို့
    await _writeRaf.flush();
  }

  ///
  /// ### Delete By Id
  ///
  Future<void> deleteById(int id) async {
    final meta = _masterIndex[id];
    if (meta == null) throw Exception('Delete ID:`$id` Not Found!.');

    await meta.deleteMark(_writeRaf);

    // RAM ပေါ်က Index တွေကနေ ဖျက်
    _masterIndex.remove(id);
    if (_childrenOfParent.containsKey(meta.parentId)) {
      _childrenOfParent[meta.parentId]!.remove(id);
    }

    _deletedCount++;
    _deletedSize += meta.dataSize;

    //ရေးပြီးကြောင်း
    await _writeRaf.flush();
    await mabyCompact();
  }

  ///
  /// ### Delete All By IdList
  ///
  Future<void> deleteAllByIdList(List<int> idList) async {
    for (var id in idList) {
      final meta = _masterIndex[id];
      if (meta == null) throw Exception('Delete ID:`$id` Not Found!.');

      await meta.deleteMark(_writeRaf);

      // RAM ပေါ်က Index တွေကနေ ဖျက်
      _masterIndex.remove(id);
      if (_childrenOfParent.containsKey(meta.parentId)) {
        _childrenOfParent[meta.parentId]!.remove(id);
      }

      _deletedCount++;
      _deletedSize += meta.dataSize;
    }
    //ရေးပြီးကြောင်း
    await _writeRaf.flush();
    // compact
    await mabyCompact();
  }

  ///
  /// Build Index
  ///
  Future<void> _buildIndexInDatabase() async {
    _clearCache();
    if (!dbFile.existsSync()) return;
    final size = await dbFile.length();
    if (size < 5) return;
    // final raf = await dbFile.open(mode: FileMode.read);
    await readRaf.setPosition(0);
    final raf = readRaf;

    final (magic, version) = await TDB2Header.readHeader(
      raf,
      requiredMagic: _config.magic,
    ); //need config
    // set
    _magic = magic;
    _version = version;

    while (await raf.position() < size) {
      try {
        final (meta, status) = await TDBRecored.getMeta(raf);

        if (status == RecordStatus.active) {
          _masterIndex[meta.id] = meta;
          if (meta.parentId != -1) {
            _childrenOfParent.putIfAbsent(meta.parentId, () => []).add(meta.id);
          }
        } else {
          // delete
          _deletedCount++;
          _deletedSize += meta.dataSize;
        }
        // calc index
        if (meta.id > _lastIndex) _lastIndex = meta.id;
      } catch (e) {
        // print('[IndexedDB:_buildIndex]: $e');
        break;
      }
    }
  }

  /// ---- Compact ----

  Future<void> mabyCompact() async {
    if (deletedCount == 0) return;
    if (deletedCount > _config.minDeletedCount &&
        deletedSize > _config.minDeletedSize) {
      await compact();
    }
  }

  Future<void> compact() async {
    if (_deletedCount == 0) return;

    final compactFile = File('${dbFile.path}.compact-tem');
    final compactRaf = await compactFile.open(mode: FileMode.write);

    // write header
    await compactRaf.writeFrom(utf8.encode(magic));
    await compactRaf.writeByte(version);

    final bufferSize = _config.compactBufferSize;
    final buffer = Uint8List(bufferSize);

    for (var meta in _masterIndex.values) {
      // go meta header
      await readRaf.setPosition(meta.offset);
      int bytesToRead = TDBRecored.headerSize + meta.dataSize;

      while (bytesToRead > 0) {
        final currentReadSize = bytesToRead > bufferSize
            ? bufferSize
            : bytesToRead;

        final bytesRead = await readRaf.readInto(buffer, 0, currentReadSize);
        // ရေးထည့်မယ်
        await compactRaf.writeFrom(buffer, 0, bytesRead);

        //ဖတ်ပြီးသားကို နှုတ်ချထား
        bytesToRead -= currentReadSize;
      }
    }

    await compactRaf.close();
    //rename
    if (dbFile.existsSync()) {
      await dbFile.delete();
    }
    await compactFile.rename(dbFile.path);
    _clearCache();
    await load();
  }

  Future<void> close() async {
    await _writeRaf.close();
    await readRaf.close();
    _isOpened = false;
  }

  void _clearCache() {
    _deletedCount = 0;
    _deletedSize = 0;
    _lastIndex = 0;
    _childrenOfParent.clear();
    _masterIndex.clear();
  }

  ///
  /// ### Delete Lock File
  ///
  Future<void> deleteLockFile() async {
    if (_dbLockFile.existsSync()) {
      await _dbLockFile.delete();
    }
  }
}
