import 'package:flutter_test/flutter_test.dart';
import 'package:snote/integrations/synadex/synadex_bridge_request.dart';

void main() {
  const callback = 'synadex://bridge/v1/result';
  const state = '0123456789abcdef';

  Uri request(String action, [Map<String, String> extra = const {}]) {
    return Uri(
      scheme: 'snotee',
      host: 'bridge',
      path: '/v1/$action',
      queryParameters: {
        'client': 'synadex',
        'state': state,
        'callback': callback,
        ...extra,
      },
    );
  }

  group('SynadexBridgeRequest v1', () {
    test('accepts connect and capabilities requests', () {
      expect(SynadexBridgeRequest.tryParse(request('connect'))?.action,
          SynadexBridgeAction.connect);
      expect(SynadexBridgeRequest.tryParse(request('capabilities'))?.action,
          SynadexBridgeAction.capabilities);
    });

    test('accepts bounded list and title-search requests', () {
      final list = SynadexBridgeRequest.tryParse(
        request('list-notes', const {'limit': '5', 'offset': '10'}),
      );
      final search = SynadexBridgeRequest.tryParse(
        request('search-notes', const {'query': 'Physics', 'limit': '3'}),
      );
      expect(list?.action, SynadexBridgeAction.listNotes);
      expect(list?.limit, 5);
      expect(list?.offset, 10);
      expect(search?.action, SynadexBridgeAction.searchNotes);
      expect(search?.query, 'Physics');
      expect(search?.limit, 3);
    });

    test('accepts get, create, open, export and import requests', () {
      expect(
        SynadexBridgeRequest.tryParse(
          request('get-note', const {'noteId': 'opaque-note_id'}),
        )?.action,
        SynadexBridgeAction.getNote,
      );
      expect(
        SynadexBridgeRequest.tryParse(
          request('create-note', const {'title': 'Physics revision'}),
        )?.title,
        'Physics revision',
      );
      expect(
        SynadexBridgeRequest.tryParse(
          request('open-note', const {'noteId': 'note-123'}),
        )?.action,
        SynadexBridgeAction.openNote,
      );
      expect(
        SynadexBridgeRequest.tryParse(
          request('export-note', const {'noteId': 'note-123'}),
        )?.action,
        SynadexBridgeAction.exportNote,
      );
      expect(
        SynadexBridgeRequest.tryParse(request('import-package'))?.action,
        SynadexBridgeAction.importPackage,
      );
    });

    test('rejects other apps and unsafe callback schemes', () {
      final otherClient = request('connect').replace(
        queryParameters: {
          'client': 'other-app',
          'state': state,
          'callback': callback,
        },
      );
      final unsafeCallback = request('connect').replace(
        queryParameters: {
          'client': 'synadex',
          'state': state,
          'callback': 'https://example.invalid/bridge',
        },
      );
      expect(SynadexBridgeRequest.tryParse(otherClient), isNull);
      expect(SynadexBridgeRequest.tryParse(unsafeCallback), isNull);
    });

    test('rejects duplicate, missing, unknown and malformed parameters', () {
      final duplicateState = Uri.parse(
        request('connect').toString() + '&state=another-state-12345',
      );
      expect(SynadexBridgeRequest.tryParse(duplicateState), isNull);
      expect(SynadexBridgeRequest.tryParse(request('delete-all')), isNull);
      expect(
        SynadexBridgeRequest.tryParse(
          request('get-note', const {'noteId': '../outside'}),
        ),
        isNull,
      );
      expect(SynadexBridgeRequest.tryParse(request('open-note')), isNull);
      expect(
        SynadexBridgeRequest.tryParse(
          request('connect', const {'unexpected': 'value'}),
        ),
        isNull,
      );
    });

    test('rejects invalid list limits and search queries', () {
      expect(
        SynadexBridgeRequest.tryParse(
          request('list-notes', const {'limit': '6'}),
        ),
        isNull,
      );
      expect(
        SynadexBridgeRequest.tryParse(
          request('list-notes', const {'offset': '-1'}),
        ),
        isNull,
      );
      expect(
        SynadexBridgeRequest.tryParse(
          request('search-notes', const {'query': ''}),
        ),
        isNull,
      );
      expect(
        SynadexBridgeRequest.tryParse(
          request('search-notes', {'query': List.filled(81, 'x').join()}),
        ),
        isNull,
      );
    });

    test('rejects malformed state, invalid IDs and oversized titles', () {
      final badState = request('connect').replace(
        queryParameters: {
          'client': 'synadex',
          'state': 'short',
          'callback': callback,
        },
      );
      expect(SynadexBridgeRequest.tryParse(badState), isNull);
      expect(
        SynadexBridgeRequest.tryParse(
          request('create-note', {'title': List.filled(121, 'x').join()}),
        ),
        isNull,
      );
      expect(
        SynadexBridgeRequest.tryParse(
          request('get-note', {'noteId': List.filled(129, 'x').join()}),
        ),
        isNull,
      );
    });

    test('rejects oversized and malformed target URIs', () {
      expect(
        SynadexBridgeRequest.tryParse(
          Uri.parse('snotee://bridge/v1/connect?' + List.filled(4100, 'x').join()),
        ),
        isNull,
      );
      expect(
        SynadexBridgeRequest.tryParse(
          Uri.parse('snotee://other/v1/connect?client=synadex&state=' +
              state +
              '&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult'),
        ),
        isNull,
      );
    });
  });
}
