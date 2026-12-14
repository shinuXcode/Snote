import 'dart:typed_data';

import 'package:indexed_db/indexed_db.dart' as idb;

import 'local_file_store_path.dart';

const _databaseName = 'snotee-local-files-v1';
const _storeName = 'files';

Future<idb.Database>? _databaseFuture;

Future<idb.Database> _openDatabase() {
  return _databaseFuture ??= _createDatabase();
}

Future<idb.Database> _createDatabase() async {
  if (!idb.IdbFactory.supported) {
    throw UnsupportedError('This browser does not provide IndexedDB storage.');
  }
  final factory = idb.IdbFactory();
  return factory.open(
    _databaseName,
    version: 1,
    onUpgradeNeeded: (event) {
      event.target.database.createObjectStore(_storeName);
    },
  );
}

String _key(String folder, String name) {
  final safeFolder = sanitizeLocalFileSegment(folder);
  final safeName = sanitizeLocalFileSegment(name);
  return 'indexeddb://$safeFolder/$safeName';
}

Future<String> writeLocalFile(String folder, String name, List<int> bytes) async {
  final database = await _openDatabase();
  final transaction = database.transactionList([_storeName], 'readwrite');
  transaction.objectStore(_storeName).put(
    Uint8List.fromList(bytes),
    _key(folder, name),
  );
  await transaction.completed;
  return _key(folder, name);
}

Future<Uint8List> readLocalFile(String path) async {
  if (!path.startsWith('indexeddb://')) {
    throw StateError('This file belongs to a different storage backend.');
  }
  final database = await _openDatabase();
  final transaction = database.transactionList([_storeName], 'readonly');
  final value = await transaction.objectStore(_storeName).getObject(path);
  await transaction.completed;
  if (value is ByteBuffer) return Uint8List.view(value);
  if (value is Uint8List) return Uint8List.fromList(value);
  if (value is List<int>) return Uint8List.fromList(value);
  throw StateError('The browser could not find the saved local file.');
}

Future<void> deleteLocalFile(String path) async {
  if (!path.startsWith('indexeddb://')) return;
  final database = await _openDatabase();
  final transaction = database.transactionList([_storeName], 'readwrite');
  transaction.objectStore(_storeName).delete(path);
  await transaction.completed;
}

Future<String> copyLocalFile(String path, String folder, String name) async {
  return writeLocalFile(folder, name, await readLocalFile(path));
}
