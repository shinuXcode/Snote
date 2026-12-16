import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// Configure the worker and SQLite WASM URLs explicitly.
///
/// Snotee is hosted below /snotee-web/ on its showcase domain. Resolving the
/// files against the browser document URL keeps SQLite working both when the
/// app is hosted at the domain root and when it is hosted under a base path.
Future<void> initializeDatabaseFactory() async {
  final base = Uri.base;
  databaseFactory = createDatabaseFactoryFfiWeb(
    options: SqfliteFfiWebOptions(
      sharedWorkerUri: base.resolve('sqflite_sw.js'),
      sqlite3WasmUri: base.resolve('sqlite3.wasm'),
    ),
  );
}
