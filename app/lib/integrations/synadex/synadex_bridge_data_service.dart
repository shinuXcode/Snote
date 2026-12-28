import 'dart:convert';
import 'dart:typed_data';

import '../../data/local/file_document_repository.dart';
import '../../data/local/notebook_transfer_service.dart';
import '../../data/local/note_repository.dart';

class SnoteeBridgeDataService {
  SnoteeBridgeDataService({
    NoteRepository? notes,
    FileDocumentRepository? documents,
  })  : _notes = notes ?? NoteRepository(),
        _documents = documents ?? FileDocumentRepository();

  final NoteRepository _notes;
  final FileDocumentRepository _documents;

  Future<Map<String, Object?>> listNotes({
    String? query,
    required int limit,
    required int offset,
  }) async {
    if (limit < 1 || limit > 5 || offset < 0) {
      throw ArgumentError('Bridge note pages must use a limit from 1 to 5 and a non-negative offset.');
    }
    // Fetch one extra row so hasMore is exact when the final page is full.
    final fetched = query == null
        ? await _notes.listAllVisible(limit: limit + 1, offset: offset)
        : await _notes.searchVisible(query, limit: limit + 1, offset: offset);
    final items = fetched.take(limit).toList(growable: false);
    return <String, Object?>{
      'items': items.map(_notePreview).toList(growable: false),
      'limit': limit,
      'offset': offset,
      'hasMore': fetched.length > limit,
      'nextOffset': offset + items.length,
      'searchScope': 'title',
    };
  }

  Future<Map<String, Object?>?> getNoteSummary(String noteId) async {
    final note = await _notes.get(noteId);
    if (note == null || note.deletedAt != null) return null;
    final assets = await _documents.listForNote(note.id);
    final contentBytes = utf8.encode(note.contentJson ?? '').length;
    final content = _decodeContent(note.contentJson);
    final pages = content['pages'];
    return <String, Object?>{
      ..._notePreview(note),
      'folderId': note.folderId,
      'contentBytes': contentBytes,
      'pageCount': pages is List ? pages.length : 0,
      'attachmentCount': assets.length,
      'attachments': assets.take(5).map((asset) => <String, Object?>{
            'id': asset.id,
            'type': asset.type,
            'name': _short(asset.name, 80),
            'size': asset.size,
            'isCover': asset.isCover,
          }).toList(growable: false),
      'attachmentsTruncated': assets.length > 5,
    };
  }

  Future<int> estimateNoteExportBytes(String noteId) async {
    final note = await _notes.get(noteId);
    if (note == null || note.deletedAt != null) {
      throw StateError('The selected note is no longer available.');
    }
    final assets = await _documents.listForNote(noteId);
    final attachmentBytes = assets.fold<int>(0, (total, asset) => total + asset.size);
    return attachmentBytes + utf8.encode(note.contentJson ?? '').length + 1024 * 1024;
  }

  Future<Uint8List> exportEncryptedNote({
    required String noteId,
    required String password,
  }) async {
    return NotebookTransferService(_notes).exportEncryptedArchiveBytes(
      password: password,
      noteId: noteId,
    );
  }

  Map<String, Object?> _notePreview(LocalNote note) => <String, Object?>{
        'id': note.id,
        'title': _short(note.title, 100),
        'noteType': note.noteType,
        'createdAt': note.createdAt,
        'updatedAt': note.updatedAt,
        'version': note.version,
        'isFavorite': note.isFavorite,
      };

  Map<String, Object?> _decodeContent(String? raw) {
    if (raw == null || raw.isEmpty) return <String, Object?>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map<String, Object?>(
          (key, value) => MapEntry(key.toString(), value),
        );
      }
    } catch (_) {}
    return <String, Object?>{};
  }

  String _short(String value, int max) =>
      value.length <= max ? value : value.substring(0, max - 1) + '…';
}
