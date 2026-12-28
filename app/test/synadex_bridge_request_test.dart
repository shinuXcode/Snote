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

  group('SynadexBridgeRequest', () {
    test('accepts a valid connection request', () {
      final parsed = SynadexBridgeRequest.tryParse(request('connect'));
      expect(parsed, isNotNull);
      expect(parsed!.action, SynadexBridgeAction.connect);
      expect(parsed.state, state);
      expect(parsed.callback.toString(), callback);
    });

    test('accepts a create-note request with a bounded title', () {
      final parsed = SynadexBridgeRequest.tryParse(
        request('create-note', const {'title': 'Physics revision'}),
      );
      expect(parsed, isNotNull);
      expect(parsed!.action, SynadexBridgeAction.createNote);
      expect(parsed.title, 'Physics revision');
    });

    test('accepts an open-note request with an opaque note ID', () {
      final parsed = SynadexBridgeRequest.tryParse(
        request('open-note', const {'noteId': '9c4a0a1f-opaque_id'}),
      );
      expect(parsed, isNotNull);
      expect(parsed!.action, SynadexBridgeAction.openNote);
      expect(parsed.noteId, '9c4a0a1f-opaque_id');
    });

    test('rejects another app or callback scheme', () {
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

    test('rejects malformed state, unsupported actions, and extra fields', () {
      final badState = request('connect').replace(
        queryParameters: {
          'client': 'synadex',
          'state': 'short',
          'callback': callback,
        },
      );
      final duplicateState = Uri.parse(
        '${request('connect')}&state=another-state-12345',
      );
      expect(SynadexBridgeRequest.tryParse(badState), isNull);
      expect(SynadexBridgeRequest.tryParse(duplicateState), isNull);
      expect(SynadexBridgeRequest.tryParse(request('delete-all')), isNull);
      expect(
        SynadexBridgeRequest.tryParse(
          request('connect', const {'unexpected': 'value'}),
        ),
        isNull,
      );
    });

    test('rejects missing note IDs and oversized titles', () {
      expect(
        SynadexBridgeRequest.tryParse(request('open-note')),
        isNull,
      );
      expect(
        SynadexBridgeRequest.tryParse(
          request('create-note', {'title': List.filled(121, 'x').join()}),
        ),
        isNull,
      );
    });
  });
}
