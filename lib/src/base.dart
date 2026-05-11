import 'dart:io';

import 'package:t_db2/src/databases/indexed_db.dart';
import 'package:t_db2/t_db2.dart';

class TDB2 {
  // singleton
  static TDB2? _instance;
  static TDB2 getInstance() {
    _instance ??= TDB2();
    return _instance!;
  }

  final IndexedDB _indexedDB = IndexedDB();
  late File _dbFile;
  final Map<Type, TDB2Adapter> _adapters = {};
  final Map<Type, TDB2Box> _boxs = {};

  Future<void> open(
    String dbPath, {
    TDB2Config? config,
    bool ifOpenedWillClose = true,
  }) async {
    if (ifOpenedWillClose) {
      await close();
    }
    _dbFile = File(dbPath);
    _indexedDB.setConfig(_dbFile, config ?? TDB2Config.empty());
    await _indexedDB.load();
  }

  ///
  /// ### Get Box`<T>`
  ///
  TDB2Box<T> getBox<T>() {
    final box = _boxs[T];
    if (box == null) {
      throw Exception('No Adapter Registerd for type `$T`');
    }
    return box as TDB2Box<T>;
  }

  ///
  /// ### Get Registered Adapter`<T>`
  ///
  TDB2Adapter<T> getAdapter<T>() {
    final adapter = _adapters[T];
    if (adapter == null) {
      throw Exception('No Adapter Registerd for type `$T`');
    }
    return adapter as TDB2Adapter<T>;
  }

  ///
  /// ### Set registerAdapterNotExists`<T>`
  ///
  /// Usage `db.registerAdapterNotExists<User>(UserAdapter());`
  ///
  Future<void> registerAdapterNotExists<T>(TDB2Adapter<T> adapter) async {
    if (_adapters.containsKey(T)) return;

    final ids = _adapters.values.map((e) => e.adapterTypeId);
    if (ids.contains(adapter.adapterTypeId)) {
      throw Exception(
        """ Duplicate Adapter: `${adapter.runtimeType}` Unique id detected: `${adapter.adapterTypeId}`\n--- Please Changed ---
        @override
        int get adapterTypeId => `${adapter.adapterTypeId}`; <<<-----
        """,
      );
    }

    _adapters[T] = adapter;
    _boxs[T] = TDB2Box<T>(db: this, indexedDB: _indexedDB, adapter: adapter);
  }

  ///
  /// ### Clear All Registered Adapter
  ///
  void clearAllAdapter() {
    _adapters.clear();
    _boxs.clear();
  }

  ///
  /// ### Database Close
  ///
  Future<void> close() async {
    if (!isOpened) return;
    await _indexedDB.close();
  }

  ///
  /// ### Maby Compact
  ///
  Future<void> mabyCompact() async {
    await _indexedDB.mabyCompact();
  }

  ///
  /// ### DB Clean Up
  ///
  Future<void> compact() async {
    await _indexedDB.compact();
  }

  ///
  /// ### Database Opened
  ///
  bool get isOpened => _indexedDB.isOpened;

  int get version => _indexedDB.version;
  String get magic => _indexedDB.magic;
  int get deletedCount => _indexedDB.deletedCount;
  int get deletedSize => _indexedDB.deletedSize;
  int get lastIndex => _indexedDB.lastIndex;

  bool get emptyData => _indexedDB.getAll().isEmpty;

  // Static
  ///
  /// ### Get Database Header
  ///
  ///Return (magic,version)
  ///
  static Future<(String, int)> getHeaderFromPath(String path) async {
    final raf = await File(path).open();
    final res = await TDB2Header.readHeader(raf);
    await raf.close();
    return res;
  }

  static int get headerSize => TDB2Header.headerSize;

  ///
  /// ### Check Header
  ///
  static Future<bool> checkHeaderFromPath(
    String path, {
    required String requiredMagic,
    required int requiredVersion,
  }) async {
    try {
      final raf = await File(path).open();
      TDB2Header.readHeader(
        raf,
        requiredMagic: requiredMagic,
        requiredVersion: requiredVersion,
      );
      await raf.close();
      return true;
    } catch (e) {
      return false;
    }
  }
}
