import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:snote/data/cloud/cloud_storage_adapters.dart';
import 'package:snote/data/cloud/cloud_sync_engine.dart';
import 'package:snote/data/local/database.dart';
import 'package:snote/data/local/folder_repository.dart';
import 'package:snote/data/local/note_repository.dart';
import 'package:snote/data/local/notebook_transfer_service.dart';
import 'package:snote/data/local/schema.dart';

class _StoredObject {
  _StoredObject(this.bytes, this.revision);
  final Uint8List bytes;
  final String revision;
}

class _MemoryCloudStore implements CloudObjectStore {
  final Map<String, _StoredObject> objects = <String, _StoredObject>{};
  int _revision = 0;

  @override
  Future<CloudObject?> read(String path) async {
    final item = objects[path];
    if (item == null) return null;
    return CloudObject(
      bytes: Uint8List.fromList(item.bytes),
      revision: item.revision,
    );
  }

  @override
  Future<String?> write(
    String path,
    List<int> bytes, {
    String? expectedRevision,
    bool createOnly = false,
  }) async {
    final current = objects[path];
    if (createOnly && current != null) {
      throw const CloudRevisionConflict('Object already exists');
    }
    if (expectedRevision != null && current?.revision != expectedRevision) {
      throw const CloudRevisionConflict('Stale revision');
    }
    final revision = 'r' + (++_revision).toString();
    objects[path] = _StoredObject(Uint8List.fromList(bytes), revision);
    return revision;
  }
}

Future<Database> _newDatabase(String path) {
  return databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: databaseVersion,
      onCreate: (db, version) async {
        await db.execute(createFoldersTable);
        await db.execute(createNotesTable);
        await db.execute(createPagesTable);
        await db.execute(createAttachmentsTable);
        await db.execute(createAppNotificationsTable);
        await db.execute(createFolderCoversTable);
      },
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database deviceA;
  late Database deviceB;
  late Directory deviceADirectory;
  late Directory deviceBDirectory;
  late _MemoryCloudStore cloud;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    deviceADirectory = await Directory.systemTemp.createTemp('snote-device-a-');
    deviceBDirectory = await Directory.systemTemp.createTemp('snote-device-b-');
    deviceA = await _newDatabase(p.join(deviceADirectory.path, 'notes.db'));
    deviceB = await _newDatabase(p.join(deviceBDirectory.path, 'notes.db'));
    cloud = _MemoryCloudStore();
  });

  tearDown(() async {
    await SnoteDatabase.resetForTesting();
    if (deviceA.isOpen) await deviceA.close();
    if (deviceB.isOpen) await deviceB.close();
    if (await deviceADirectory.exists()) await deviceADirectory.delete(recursive: true);
    if (await deviceBDirectory.exists()) await deviceBDirectory.delete(recursive: true);
  });

  test('two independent devices sync notes and preserve simultaneous edits', () async {
    final secretsA = MemoryCloudSyncSecretStore();
    final secretsB = MemoryCloudSyncSecretStore();
    final repoA = NoteRepository();
    final repoB = NoteRepository();
    const password = 'shared-vault-password';

    SnoteDatabase.setDatabaseForTesting(deviceA);
    final folderA = await FolderRepository().create(name: 'Science');
    final noteA = await repoA.create(title: 'Shared notebook', folderId: folderA.id);
    await repoA.saveContent(noteA.id, {
      'version': 5,
      'pages': <Map<String, Object?>>[],
      'text': 'first device',
    });

    final engineA = CloudSyncEngine(
      store: cloud,
      notes: repoA,
      transfer: NotebookTransferService(repoA),
      secretStore: secretsA,
      storageKey: 'test-provider',
    );
    final firstPush = await engineA.sync(password: password);
    expect(firstPush.uploaded, 1);

    SnoteDatabase.setDatabaseForTesting(deviceB);
    final engineB = CloudSyncEngine(
      store: cloud,
      notes: repoB,
      transfer: NotebookTransferService(repoB),
      secretStore: secretsB,
      storageKey: 'test-provider',
    );
    final firstPull = await engineB.sync(password: password);
    expect(firstPull.downloaded, 1);

    var mirrored = await repoB.get(noteA.id);
    expect(mirrored, isNotNull);
    expect(mirrored!.id, noteA.id);
    expect(jsonDecode(mirrored.contentJson!)['text'], 'first device');

    await repoB.saveContent(noteA.id, {
      'version': 5,
      'pages': <Map<String, Object?>>[],
      'text': 'updated on device B',
    });
    await engineB.sync(password: password);

    SnoteDatabase.setDatabaseForTesting(deviceA);
    final oneSidedPull = await engineA.sync(password: password);
    expect(oneSidedPull.downloaded, 1);
    final updatedA = await repoA.get(noteA.id);
    expect(jsonDecode(updatedA!.contentJson!)['text'], 'updated on device B');

    // Folder metadata is part of the sync fingerprint and is carried by
    // note snapshots, even when the note's own content was not edited.
    await FolderRepository().rename(folderA.id, 'Science - Updated');
    await engineA.sync(password: password);
    SnoteDatabase.setDatabaseForTesting(deviceB);
    await engineB.sync(password: password);
    expect((await FolderRepository().get(folderA.id))!.name, 'Science - Updated');

    SnoteDatabase.setDatabaseForTesting(deviceA);
    await repoA.saveContent(noteA.id, {
      'version': 5,
      'pages': <Map<String, Object?>>[],
      'text': 'concurrent edit from A',
    });
    await engineA.sync(password: password);

    SnoteDatabase.setDatabaseForTesting(deviceB);
    await repoB.saveContent(noteA.id, {
      'version': 5,
      'pages': <Map<String, Object?>>[],
      'text': 'concurrent edit from B',
    });
    final conflictResult = await engineB.sync(password: password);

    expect(conflictResult.conflicts, 1);
    final allNotes = await repoB.listAllVisible();
    expect(allNotes.length, 2);
    expect(
      allNotes.any((note) => note.title.contains('conflict copy from')),
      isTrue,
    );
    expect(jsonDecode((await repoB.get(noteA.id))!.contentJson!)['text'], 'concurrent edit from B');

    // A local deletion must propagate as a tombstone and must not be
    // resurrected by the remote-only import pass on later syncs.
    await repoB.delete(noteA.id);
    await engineB.sync(password: password);
    SnoteDatabase.setDatabaseForTesting(deviceA);
    await engineA.sync(password: password);
    expect((await repoA.get(noteA.id))!.deletedAt, isNotNull);
    await engineA.sync(password: password);
    expect((await repoA.get(noteA.id))!.deletedAt, isNotNull);
  });
}
