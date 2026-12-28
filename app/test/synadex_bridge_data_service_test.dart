import 'package:flutter_test/flutter_test.dart';
import 'package:snote/data/local/file_document_repository.dart';
import 'package:snote/data/local/note_repository.dart';
import 'package:snote/integrations/synadex/synadex_bridge_data_service.dart';

class _FakeNotes extends NoteRepository {
  _FakeNotes(this.items);

  final List<LocalNote> items;

  @override
  Future<List<LocalNote>> listAllVisible({int? limit, int offset = 0}) async {
    final start = offset.clamp(0, items.length).toInt();
    final end = limit == null
        ? items.length
        : (start + limit).clamp(0, items.length).toInt();
    return items.sublist(start, end);
  }

  @override
  Future<List<LocalNote>> searchVisible(
    String query, {
    int limit = 10000,
    int offset = 0,
  }) async {
    final matches = items
        .where((note) => note.title.toLowerCase().contains(query.toLowerCase()))
        .toList(growable: false);
    final start = offset.clamp(0, matches.length).toInt();
    final end = (start + limit).clamp(0, matches.length).toInt();
    return matches.sublist(start, end);
  }

  @override
  Future<LocalNote?> get(String id) async {
    for (final note in items) {
      if (note.id == id) return note;
    }
    return null;
  }
}

class _FakeDocuments extends FileDocumentRepository {
  _FakeDocuments(this.items);

  final List<DocumentAsset> items;

  @override
  Future<List<DocumentAsset>> listForNote(String noteId) async =>
      items.where((asset) => asset.noteId == noteId).toList(growable: false);
}

LocalNote _note(int index, {String? content}) => LocalNote(
      id: 'note-$index',
      title: 'Physics $index',
      noteType: 'handwriting',
      contentJson: content,
      createdAt: 1000 + index,
      updatedAt: 2000 + index,
      version: 3,
    );

void main() {
  group('SnoteeBridgeDataService', () {
    test('reports exact hasMore and nextOffset for a full final page', () async {
      final notes = _FakeNotes(List.generate(6, _note));
      final bridge = SnoteeBridgeDataService(notes: notes);

      final firstPage = await bridge.listNotes(limit: 5, offset: 0);
      final secondPage = await bridge.listNotes(limit: 5, offset: 5);

      expect((firstPage['items'] as List).length, 5);
      expect(firstPage['hasMore'], isTrue);
      expect(firstPage['nextOffset'], 5);
      expect((secondPage['items'] as List).length, 1);
      expect(secondPage['hasMore'], isFalse);
      expect(secondPage['nextOffset'], 6);
    });

    test('searches titles only and reports its search scope', () async {
      final notes = _FakeNotes([
        _note(1),
        _note(2),
      ]);
      final bridge = SnoteeBridgeDataService(notes: notes);
      final result = await bridge.listNotes(
        query: 'physics 2',
        limit: 5,
        offset: 0,
      );

      expect(result['searchScope'], 'title');
      expect((result['items'] as List).length, 1);
      expect(((result['items'] as List).single as Map)['title'], 'Physics 2');
    });

    test('returns note summaries without note bodies or local file paths', () async {
      final note = _note(1, content: '{"pages":[{},{}],"privateText":"do not export"}');
      final asset = DocumentAsset(
        id: 'asset-1',
        noteId: note.id,
        type: 'pdf',
        localPath: '/private/app/files/secret.pdf',
        name: 'lesson.pdf',
        size: 2048,
        isCover: false,
        metadata: const {},
      );
      final bridge = SnoteeBridgeDataService(
        notes: _FakeNotes([note]),
        documents: _FakeDocuments([asset]),
      );

      final summary = await bridge.getNoteSummary(note.id);
      expect(summary, isNotNull);
      expect(summary!['pageCount'], 2);
      expect(summary['attachmentCount'], 1);
      expect(summary.containsKey('contentJson'), isFalse);
      expect(summary.containsKey('localPath'), isFalse);
      final attachments = summary['attachments'] as List;
      expect((attachments.single as Map).containsKey('localPath'), isFalse);
    });

    test('rejects page limits outside the bridge contract', () async {
      final bridge = SnoteeBridgeDataService(notes: _FakeNotes(const []));
      await expectLater(bridge.listNotes(limit: 0, offset: 0), throwsArgumentError);
      await expectLater(bridge.listNotes(limit: 6, offset: 0), throwsArgumentError);
      await expectLater(bridge.listNotes(limit: 5, offset: -1), throwsArgumentError);
    });
  });
}
