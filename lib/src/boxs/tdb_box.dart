import 'package:t_db2/src/databases/indexed_db.dart';
import 'package:t_db2/src/databases/record_meta.dart';
import 'package:t_db2/src/databases/tdb_recored.dart';
import 'package:t_db2/t_db2.dart';

class TDB2Box<T> {
  final IndexedDB _indexedDB;
  final TDB2Adapter<T> _adapter;
  const TDB2Box({
    required TDB2 db,
    required IndexedDB indexedDB,
    required TDB2Adapter<T> adapter,
  }) : _indexedDB = indexedDB,
       _adapter = adapter;

  ///
  /// ### Add `Box<T>`
  ///
  /// `parentId` ?? ` adapter.parentId(value),`
  ///
  /// Return `generatedId`
  ///
  Future<int> add(T value, {int? parentId}) async {
    final map = _adapter.toMap(value);
    final generatedId = _indexedDB.generatedId();
    map['id'] = generatedId;
    map['auto_id'] = generatedId;

    await _indexedDB.add(
      TDBRecored(
        id: generatedId,
        adapterTypeId: _adapter.adapterTypeId,
        parentId: parentId ?? _adapter.parentId(value),
        data: _adapter.compress(_adapter.toJson(map)),
      ),
    );
    return generatedId;
  }

  ///
  /// ### Update By Id `Box<T>`
  ///
  ///
  Future<void> updateById(int id, T value) async {
    final map = _adapter.toMap(value);
    map['id'] = id;
    map['autoId'] = id;
    await _indexedDB.updateById(
      id,
      TDBRecored(
        id: id,
        adapterTypeId: _adapter.adapterTypeId,
        parentId: _adapter.parentId(value),
        data: _adapter.compress(_adapter.toJson(map)),
      ),
    );
  }

  ///
  /// ### Add All `Box<T>`
  ///
  Future<void> addAll(List<T> values) async {
    final records = <TDBRecored>[];
    for (var value in values) {
      final map = _adapter.toMap(value);
      final generatedId = _indexedDB.generatedId();
      map['id'] = generatedId;
      map['auto_id'] = generatedId;

      records.add(
        TDBRecored(
          id: generatedId,
          adapterTypeId: _adapter.adapterTypeId,
          parentId: _adapter.parentId(value),
          data: _adapter.compress(_adapter.toJson(map)),
        ),
      );
    }
    return await _indexedDB.addMulti(records);
  }

  ///
  /// ### Read All `Box<List<T>>`
  ///
  Future<List<T>> getAll({int? parentId}) async {
    final list = <T>[];
    for (var meta in _indexedDB.getAll(parentId: parentId)) {
      if (meta.adapterTypeId != -1 &&
          meta.adapterTypeId != _adapter.adapterTypeId) {
        continue;
      }
      final data = await meta.getData(_indexedDB.readRaf);
      final map = _adapter.fromJson(_adapter.decompress(data));
      list.add(_adapter.fromMap(map));
      // print(meta.offset);
    }
    return list;
  }

  ///
  /// ### Query All `Box<List<T>>`
  ///
  Future<List<T>> queryAll(bool Function(T value) test, {int? parentId}) async {
    final list = <T>[];
    for (var item in await getAll(parentId: parentId)) {
      if (test(item)) {
        list.add(item);
      }
    }
    return list;
  }

  ///
  /// ### Get One `Box<T?>`
  ///
  Future<T?> getOne(bool Function(T value) test, {int? parentId}) async {
    for (var item in await getAll(parentId: parentId)) {
      if (test(item)) return item;
    }
    return null;
  }

  ///
  /// ### Delete By Id `Box<T>`
  ///
  /// childItemsWillDelete=true -> '`TDBAdapter` in `int parentId(T value) => -1;`'
  ///
  /// childItemsWillDelete=true -> All Child List Will Delele
  ///
  Future<void> deleteById(int id, {bool childItemsWillDelete = false}) async {
    await _indexedDB.deleteById(id);
    // child items will delete
    if (childItemsWillDelete) {
      final list = _indexedDB.getAll(parentId: id).map((e) => e.id).toList();
      await _indexedDB.deleteAllByIdList(list);
    }
  }

  ///
  /// ### Delete All `Box<List<T>>`
  ///
  Future<void> deleteAll() async {
    final values = await getAll();
    final ids = values.map((e) => _adapter.getId(e)).toList();
    await _indexedDB.deleteAllByIdList(ids);
  }

  ///
  /// ### Delete All `Box<List<T>>`
  ///
  Future<void> deleteAllByIds(List<int> ids) async {
    await _indexedDB.deleteAllByIdList(ids);
  }

  ///
  /// ### Read All Stream `Box<T>`
  ///
  Stream<T> getAllStream({int? parentId}) async* {
    for (var meta in _indexedDB.getAll(parentId: parentId)) {
      if (meta.adapterTypeId != -1 &&
          meta.adapterTypeId != _adapter.adapterTypeId) {
        continue;
      }
      final data = await meta.getData(_indexedDB.readRaf);
      final map = _adapter.fromJson(_adapter.decompress(data));
      yield _adapter.fromMap(map);
    }
  }

  ///
  /// ### Query All With Stream `Box<List<T>>`
  ///
  Stream<T> queryAllStream(
    bool Function(T value) test, {
    int? parentId,
  }) async* {
    await for (var item in getAllStream(parentId: parentId)) {
      if (test(item)) {
        yield item;
      }
    }
  }

  ///
  /// ### Get One With Stream`Box<T?>`
  ///
  Stream<T?> getOneStream(bool Function(T value) test, {int? parentId}) async* {
    await for (var item in getAllStream(parentId: parentId)) {
      if (test(item)) {
        yield item;
        return;
      }
    }
    yield null;
  }
}
