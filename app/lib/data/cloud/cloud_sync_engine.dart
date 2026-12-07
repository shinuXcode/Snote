import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../local/file_document_repository.dart';
import '../local/folder_repository.dart';
import '../local/note_repository.dart';
import '../local/notebook_transfer_service.dart';
import 'cloud_storage_adapters.dart';

abstract interface class CloudSyncSecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class FlutterCloudSyncSecretStore implements CloudSyncSecretStore {
  FlutterCloudSyncSecretStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
}

/// In-memory implementation for deterministic multi-device sync tests.
class MemoryCloudSyncSecretStore implements CloudSyncSecretStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

class CloudSyncReport {
  const CloudSyncReport({
    required this.uploaded,
    required this.downloaded,
    required this.conflicts,
    required this.unchanged,
  });

  final int uploaded;
  final int downloaded;
  final int conflicts;
  final int unchanged;
}

/// Local-first sync built around immutable encrypted note snapshots.
///
/// The remote manifest is updated with conditional revisions. When both
/// devices changed the same note since their common baseline, the remote
/// version is imported as a clearly named conflict copy and the local version
/// remains intact. No last-write-wins overwrite is performed.
class CloudSyncEngine {
  CloudSyncEngine({
    required this.store,
    NoteRepository? notes,
    NotebookTransferService? transfer,
    FileDocumentRepository? documents,
    FlutterSecureStorage? secureStorage,
    CloudSyncSecretStore? secretStore,
    this.storageKey = 'default',
  })  : _notes = notes ?? NoteRepository(),
        _transfer = transfer ?? NotebookTransferService(notes ?? NoteRepository()),
        _documents = documents ?? FileDocumentRepository(),
        _secrets = secretStore ?? FlutterCloudSyncSecretStore(secureStorage);

  final CloudObjectStore store;
  final NoteRepository _notes;
  final NotebookTransferService _transfer;
  final FileDocumentRepository _documents;
  final CloudSyncSecretStore _secrets;
  final String storageKey;

  String get _manifestPath => 'snotee-sync/manifest.json';
  String get _baselineKey => 'byoc.sync.$storageKey.baselines';
  String get _deviceKey => 'byoc.sync.$storageKey.device_id';

  Future<String> _deviceId() async {
    final current = await _secrets.read(_deviceKey);
    if (current != null && current.isNotEmpty) return current;
    final generated = '${DateTime.now().microsecondsSinceEpoch}-${sha256.convert(utf8.encode(DateTime.now().toIso8601String())).toString().substring(0, 12)}';
    await _secrets.write(_deviceKey, generated);
    return generated;
  }

  Future<Map<String, String>> _readBaselines() async {
    final raw = await _secrets.read(_baselineKey);
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value.toString()));
      }
    } catch (_) {}
    return <String, String>{};
  }

  Future<void> _writeBaselines(Map<String, String> values) =>
      _secrets.write(_baselineKey, jsonEncode(values));

  Future<String> _hashNote(LocalNote note) async {
    var content = note.contentJson ?? '';
    final assets = await _documents.listForNote(note.id);
    final assetDigests = <Map<String, Object?>>[];
    for (var index = 0; index < assets.length; index++) {
      final asset = assets[index];
      content = content.replaceAll(asset.id, '__snote_asset_${index}__');
      final bytes = await _documents.readBytes(asset);
      assetDigests.add({
        'index': index,
        'name': asset.name,
        'type': asset.type,
        'size': bytes.length,
        'sha256': sha256.convert(bytes).toString(),
      });
    }
    final folderChain = <Map<String, Object?>>[];
    final folderRepository = FolderRepository();
    final visitedFolders = <String>{};
    var parentFolderId = note.folderId;
    while (parentFolderId != null && visitedFolders.add(parentFolderId)) {
      final folder = await folderRepository.get(parentFolderId);
      if (folder == null) break;
      folderChain.add({
        'id': folder.id,
        'parentId': folder.parentId,
        'name': folder.name,
        'colorValue': folder.colorValue,
        'iconKey': folder.iconKey,
        'sortOrder': folder.sortOrder,
        'isFavorite': folder.isFavorite,
      });
      parentFolderId = folder.parentId;
    }
    final canonical = jsonEncode({
      'id': note.id,
      'title': note.title,
      'folderId': note.folderId,
      'folderChain': folderChain,
      'noteType': note.noteType,
      'createdAt': note.createdAt,
      'updatedAt': note.updatedAt,
      'deletedAt': note.deletedAt,
      'isFavorite': note.isFavorite,
      'content': content,
      'attachments': assetDigests,
    });
    return sha256.convert(utf8.encode(canonical)).toString();
  }

  Map<String, dynamic> _decodeManifest(CloudObject? object) {
    if (object == null) {
      return <String, dynamic>{
        'format': 'snotee-sync-manifest-v1',
        'updatedAt': DateTime.now().toUtc().millisecondsSinceEpoch,
        'notes': <String, dynamic>{},
      };
    }
    final decoded = jsonDecode(utf8.decode(object.bytes));
    if (decoded is! Map || decoded['format'] != 'snotee-sync-manifest-v1' || decoded['notes'] is! Map) {
      throw const FormatException('The cloud sync manifest is invalid or from an unsupported version.');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Map<String, dynamic> _entry(Map<String, dynamic> notes, String id) {
    final value = notes[id];
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{'versions': <dynamic>[]};
  }

  List<Map<String, dynamic>> _versions(Map<String, dynamic> entry) {
    final raw = entry['versions'];
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }

  Map<String, dynamic> _head(Map<String, dynamic> entry) {
    final value = entry['head'];
    return value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> _uploadSnapshot({
    required LocalNote note,
    required String hash,
    required String deviceId,
    required String password,
  }) async {
    final path = 'snotee-sync/snapshots/$deviceId/${note.id}/$hash.snote';
    final bytes = await _transfer.exportEncryptedArchiveBytes(
      password: password,
      noteId: note.id,
    );
    try {
      await store.write(path, bytes, createOnly: true);
    } on CloudRevisionConflict {
      final existing = await store.read(path);
      if (existing == null) rethrow;
    }
    return <String, dynamic>{
      'hash': hash,
      'file': path,
      'updatedAt': note.updatedAt,
      'deviceId': deviceId,
      'deleted': false,
    };
  }

  void _appendVersion(Map<String, dynamic> entry, Map<String, dynamic> next) {
    final versions = _versions(entry);
    final currentHead = _head(entry);
    if (currentHead.isNotEmpty &&
        !versions.any((item) => item['file'] == currentHead['file'])) {
      versions.add(currentHead);
    }
    if (!versions.any((item) => item['file'] == next['file'])) {
      versions.add(next);
    }
    entry['versions'] = versions;
    entry['head'] = next;
  }

  Future<void> _importRemote({
    required Map<String, dynamic> head,
    required String password,
    required bool preserveIds,
    String titleSuffix = '',
  }) async {
    final path = head['file']?.toString();
    if (path == null || path.isEmpty) throw const FormatException('A cloud note revision has no file path.');
    final object = await store.read(path);
    if (object == null) throw StateError('A cloud note snapshot is missing: $path');
    await _transfer.importEncryptedArchiveBytes(
      object.bytes,
      password: password,
      preserveIds: preserveIds,
      titleSuffix: titleSuffix,
    );
  }

  Future<CloudSyncReport> sync({required String password}) async {
    if (password.length < 8) throw ArgumentError('The sync encryption password must contain at least 8 characters.');
    final deviceId = await _deviceId();
    final baselines = await _readBaselines();
    final manifestObject = await store.read(_manifestPath);
    if (manifestObject != null && (manifestObject.revision == null || manifestObject.revision!.isEmpty)) {
      throw StateError('This storage provider did not return a file revision. Snotee cannot safely sync concurrent edits without conditional writes.');
    }
    final manifest = _decodeManifest(manifestObject);
    final remoteNotes = Map<String, dynamic>.from(manifest['notes'] as Map);
    final localNotes = await _notes.listAllVisible();
    final localTrash = await _notes.listTrash();
    final localIds = localNotes.map((note) => note.id).toSet();
    final localTrashIds = localTrash.map((note) => note.id).toSet();
    final allLocalIds = <String>{...localIds, ...localTrashIds};
    var uploaded = 0;
    var downloaded = 0;
    var conflicts = 0;
    var unchanged = 0;
    final nextBaselines = Map<String, String>.from(baselines);

    for (final note in localNotes) {
      final localHash = await _hashNote(note);
      final entry = _entry(remoteNotes, note.id);
      final remoteHead = _head(entry);
      if (remoteHead['deleted'] == true) {
        // Deletion resolution is handled in the tombstone pass below.
        continue;
      }
      if (remoteHead.isEmpty) {
        final head = await _uploadSnapshot(note: note, hash: localHash, deviceId: deviceId, password: password);
        _appendVersion(entry, head);
        remoteNotes[note.id] = entry;
        nextBaselines[note.id] = localHash;
        uploaded++;
        continue;
      }

      final remoteHash = remoteHead['hash']?.toString() ?? '';
      if (remoteHash == localHash) {
        nextBaselines[note.id] = localHash;
        unchanged++;
        continue;
      }

      final baseline = baselines[note.id];
      final localChanged = baseline == null || baseline != localHash;
      final remoteChanged = baseline == null || baseline != remoteHash;
      if (localChanged && remoteChanged) {
        await _importRemote(
          head: remoteHead,
          password: password,
          preserveIds: false,
          titleSuffix: ' (conflict copy from ${remoteHead['deviceId'] ?? 'another device'})',
        );
        final localHead = await _uploadSnapshot(
          note: note,
          hash: localHash,
          deviceId: deviceId,
          password: password,
        );
        _appendVersion(entry, localHead);
        remoteNotes[note.id] = entry;
        nextBaselines[note.id] = localHash;
        conflicts++;
        uploaded++;
      } else if (!localChanged) {
        await _importRemote(
          head: remoteHead,
          password: password,
          preserveIds: true,
        );
        nextBaselines[note.id] = remoteHash;
        downloaded++;
      } else {
        final localHead = await _uploadSnapshot(
          note: note,
          hash: localHash,
          deviceId: deviceId,
          password: password,
        );
        _appendVersion(entry, localHead);
        remoteNotes[note.id] = entry;
        nextBaselines[note.id] = localHash;
        uploaded++;
      }
    }

    // Propagate local trash as a tombstone only for notes that were previously
    // present in the shared vault. A remote edit is preserved as a conflict copy.
    for (final note in localTrash) {
      final entry = _entry(remoteNotes, note.id);
      final remoteHead = _head(entry);
      if (remoteHead.isEmpty || remoteHead['deleted'] == true) continue;
      final baseline = baselines[note.id];
      final remoteHash = remoteHead['hash']?.toString() ?? '';
      if (baseline == null || baseline != remoteHash) {
        await _importRemote(
          head: remoteHead,
          password: password,
          preserveIds: false,
          titleSuffix: ' (recovered before deletion from ${remoteHead['deviceId'] ?? 'another device'})',
        );
        conflicts++;
      }
      final deletedAt = note.deletedAt ?? DateTime.now().millisecondsSinceEpoch;
      _appendVersion(entry, <String, dynamic>{
        'deleted': true,
        'deletedAt': deletedAt,
        'updatedAt': deletedAt,
        'deviceId': deviceId,
      });
      remoteNotes[note.id] = entry;
      nextBaselines[note.id] = 'deleted:$deletedAt';
    }

    // Apply remote tombstones only when this device has not edited the note
    // since its last successful sync. Otherwise publish the local version.
    for (final item in remoteNotes.entries) {
      final entry = _entry(remoteNotes, item.key);
      final head = _head(entry);
      if (head.isEmpty) continue;
      if (head['deleted'] == true) {
        if (localTrashIds.contains(item.key)) {
          nextBaselines[item.key] = 'deleted:${head['deletedAt'] ?? head['updatedAt'] ?? 0}';
          continue;
        }
        final local = await _notes.get(item.key);
        if (local == null) continue;
        final localHash = await _hashNote(local);
        final baseline = baselines[item.key];
        if (baseline != null && baseline == localHash) {
          await _notes.delete(item.key);
          nextBaselines[item.key] = 'deleted:${head['deletedAt'] ?? head['updatedAt'] ?? 0}';
        } else {
          final localHead = await _uploadSnapshot(
            note: local,
            hash: localHash,
            deviceId: deviceId,
            password: password,
          );
          _appendVersion(entry, localHead);
          remoteNotes[item.key] = entry;
          nextBaselines[item.key] = localHash;
          conflicts++;
          uploaded++;
        }
        continue;
      }
      if (allLocalIds.contains(item.key)) continue;
      await _importRemote(head: head, password: password, preserveIds: true);
      nextBaselines[item.key] = head['hash']?.toString() ?? '';
      downloaded++;
    }

    manifest['notes'] = remoteNotes;
    manifest['updatedAt'] = DateTime.now().toUtc().millisecondsSinceEpoch;
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(manifest)));
    await store.write(
      _manifestPath,
      bytes,
      expectedRevision: manifestObject?.revision,
      createOnly: manifestObject == null,
    );
    await _writeBaselines(nextBaselines);
    return CloudSyncReport(
      uploaded: uploaded,
      downloaded: downloaded,
      conflicts: conflicts,
      unchanged: unchanged,
    );
  }
}
