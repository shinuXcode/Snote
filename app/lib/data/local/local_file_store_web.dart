import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'local_file_store_path.dart';

const _databaseName = 'snotee-local-files-v1';
const _storeName = 'files';

Future<html.IdbDatabase>? _databaseFuture;

Future<void> _waitForRequest(html.IdbRequest request) async {
  await Future.any<void>([
    request.onSuccess.first.then((_) {}),
    request.onError.first.then((_) {
      throw StateError('The browser could not read or write a local file.');
    }),
  ]);
}

Future<html.IdbDatabase> _openDatabase() {
  return _databaseFuture ??= _createDatabase();
}

Future<html.IdbDatabase> _createDatabase() async {
  final factory = html.window.indexedDB;
  if (factory == null) {
    throw UnsupportedError('This browser does not provide IndexedDB storage.');
  }
  late html.IdbOpenDbRequest request;
  request = factory.open(
    _databaseName,
    version: 1,
    onUpgradeNeeded: (_) {
      final database = request.result as html.IdbDatabase;
      database.createObjectStore(_storeName);
    },
  );
  await _waitForRequest(request);
  return request.result as html.IdbDatabase;
}

Future<void> _waitForTransaction(html.IdbTransaction transaction) async {
  await Future.any<void>([
    transaction.onComplete.first.then((_) {}),
    transaction.onAbort.first.then((_) {
      throw StateError('The browser cancelled the local file transaction.');
    }),
    transaction.onError.first.then((_) {
      throw StateError('The browser could not commit the local file transaction.');
    }),
  ]);
}

String _key(String folder, String name) {
  final safeFolder = sanitizeLocalFileSegment(folder);
  final safeName = sanitizeLocalFileSegment(name);
  return 'indexeddb://$safeFolder/$safeName';
}

Future<String> writeLocalFile(String folder, String name, List<int> bytes) async {
  final database = await _openDatabase();
  final transaction = database.transaction(_storeName, 'readwrite');
  final request = transaction.objectStore(_storeName).put(
    Uint8List.fromList(bytes),
    _key(folder, name),
  );
  final committed = _waitForTransaction(transaction);
  await _waitForRequest(request);
  await committed;
  return _key(folder, name);
}

Future<Uint8List> readLocalFile(String path) async {
  if (!path.startsWith('indexeddb://')) {
    throw StateError('This file belongs to a different storage backend.');
  }
  final database = await _openDatabase();
  final transaction = database.transaction(_storeName, 'readonly');
  final request = transaction.objectStore(_storeName).getObject(path);
  final committed = _waitForTransaction(transaction);
  await request.onSuccess.first;
  await committed;
  final value = request.result;
  if (value is ByteBuffer) return Uint8List.view(value);
  if (value is Uint8List) return Uint8List.fromList(value);
  if (value is List<int>) return Uint8List.fromList(value);
  throw StateError('The browser could not find the saved local file.');
}

Future<void> deleteLocalFile(String path) async {
  if (!path.startsWith('indexeddb://')) return;
  final database = await _openDatabase();
  final transaction = database.transaction(_storeName, 'readwrite');
  final request = transaction.objectStore(_storeName).delete(path);
  final committed = _waitForTransaction(transaction);
  await request.onSuccess.first;
  await committed;
}

Future<String> copyLocalFile(String path, String folder, String name) async {
  return writeLocalFile(folder, name, await readLocalFile(path));
}
