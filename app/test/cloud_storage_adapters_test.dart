import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:snote/data/cloud/cloud_storage_adapters.dart';
import 'package:snote/data/cloud/webdav_client.dart';

String header(Map<String, String> headers, String name) => headers.entries
    .firstWhere((entry) => entry.key.toLowerCase() == name.toLowerCase())
    .value;

void main() {
  group('Cloud storage adapters', () {
    test('WebDAV adapter creates the configured prefix before writing sync files', () async {
      final requests = <http.Request>[];
      final client = WebDavClient(
        serverUri: Uri.parse('https://cloud.example.test/remote.php/dav/files/user/'),
        username: 'alice',
        appPassword: 'app-password',
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'MKCOL') return http.Response('', 201);
          if (request.method == 'PUT') return http.Response('', 201, headers: {'etag': '"webdav-1"'});
          return http.Response('', 405);
        }),
      );
      final store = WebDavObjectStore(client, prefix: 'Snotee');

      await store.write('snotee-sync/manifest.json', [1, 2], createOnly: true);

      expect(requests.map((request) => request.method).toList(), ['MKCOL', 'MKCOL', 'PUT']);
      expect(requests.last.url.path, '/remote.php/dav/files/user/Snotee/snotee-sync/manifest.json');
      await client.close();
    });

    test('WebDAV maps 409 and 412 conditional writes to shared sync conflicts', () async {
      for (final statusCode in [409, 412]) {
        final client = WebDavClient(
          serverUri: Uri.parse('https://cloud.example.test/remote.php/dav/files/user/'),
          username: 'alice',
          appPassword: 'app-password',
          client: MockClient((request) async {
            if (request.method == 'MKCOL') return http.Response('', 201);
            if (request.method == 'PUT') {
              return http.Response('', statusCode);
            }
            return http.Response('', 405);
          }),
        );
        final store = WebDavObjectStore(client, prefix: 'Snotee');

        await expectLater(
          store.write(
            'snotee-sync/snapshots/device/note/hash.snote',
            [1, 2, 3],
            createOnly: true,
          ),
          throwsA(isA<CloudRevisionConflict>()),
          reason: 'HTTP $statusCode must enter the common sync conflict path',
        );
        await client.close();
      }
    });

    test('Google Drive reads an appDataFolder object and uses its ETag', () async {
      final requests = <http.Request>[];
      final store = GoogleDriveObjectStore(
        accessToken: 'test-token',
        client: MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/files') && request.url.queryParameters['q'] != null) {
            return http.Response(
              jsonEncode({'files': [{'id': 'drive-file-1', 'name': 'test'}]}),
              200,
            );
          }
          if (request.url.path.endsWith('/files/drive-file-1') &&
              request.url.queryParameters['alt'] == null) {
            return http.Response('{"id":"drive-file-1","version":"4"}', 200,
                headers: {'etag': '"drive-etag-4"'});
          }
          if (request.url.path.endsWith('/files/drive-file-1') &&
              request.url.queryParameters['alt'] == 'media') {
            return http.Response.bytes([1, 2, 3], 200,
                headers: {'etag': '"drive-etag-4"'});
          }
          return http.Response('unexpected request', 500);
        }),
      );

      final object = await store.read('snotee-sync/manifest.json');

      expect(object, isNotNull);
      expect(object!.bytes, [1, 2, 3]);
      expect(object.revision, '"drive-etag-4"');
      expect(header(requests.first.headers, 'authorization'), 'Bearer test-token');
      await store.close();
    });

    test('Google Drive refuses ambiguous duplicate manifest names', () async {
      final store = GoogleDriveObjectStore(
        accessToken: 'drive-token',
        client: MockClient((request) async => http.Response(
          jsonEncode({
            'files': [
              {'id': 'manifest-a', 'name': 'duplicate'},
              {'id': 'manifest-b', 'name': 'duplicate'},
            ],
          }),
          200,
        )),
      );

      await expectLater(
        store.read('snotee-sync/manifest.json'),
        throwsA(isA<StateError>()),
      );
      await store.close();
    });

    test('Dropbox creates its app-folder path and uses add mode for immutable files', () async {
      final requests = <http.Request>[];
      final store = DropboxObjectStore(
        accessToken: 'dropbox-token',
        client: MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/files/create_folder_v2')) {
            return http.Response('{"metadata":{"name":"folder"}}', 200);
          }
          if (request.url.path.endsWith('/files/upload')) {
            return http.Response('{"rev":"rev-1"}', 200);
          }
          return http.Response('unexpected request', 500);
        }),
      );

      final revision = await store.write(
        'snotee-sync/snapshots/device/note/hash.snote',
        [4, 5, 6],
        createOnly: true,
      );

      expect(revision, 'rev-1');
      final upload = requests.last;
      final args = jsonDecode(header(upload.headers, 'Dropbox-API-Arg')) as Map;
      expect(args['mode'], {'.tag': 'add'});
      expect(args['strict_conflict'], true);
      expect(args['path'], '/Snotee/snotee-sync/snapshots/device/note/hash.snote');
      expect(requests.where((request) => request.url.path.endsWith('/files/create_folder_v2')).length, 5);
      await store.close();
    });

    test('OneDrive writes to app root with create-only protection', () async {
      late http.Request captured;
      final store = OneDriveObjectStore(
        accessToken: 'graph-token',
        client: MockClient((request) async {
          captured = request;
          return http.Response('{"eTag":"graph-etag-1"}', 201);
        }),
      );

      final revision = await store.write(
        'snotee-sync/manifest.json',
        [7, 8, 9],
        createOnly: true,
      );

      expect(revision, 'graph-etag-1');
      expect(captured.method, 'PUT');
      expect(captured.url.toString(), contains('/drive/special/approot:/snotee_'));
      expect(header(captured.headers, 'If-None-Match'), '*');
      expect(header(captured.headers, 'Authorization'), 'Bearer graph-token');
      await store.close();
    });

    test('OneDrive follows preauthenticated download redirects without forwarding bearer tokens', () async {
      final requests = <http.Request>[];
      final store = OneDriveObjectStore(
        accessToken: 'graph-token',
        client: MockClient((request) async {
          requests.add(request);
          if (request.url.host == 'graph.microsoft.com' &&
              request.url.path.endsWith('/content')) {
            return http.Response('', 302, headers: {
              'location': 'https://download.example.test/preauthenticated-object',
            });
          }
          if (request.url.host == 'download.example.test') {
            return http.Response.bytes([21, 22, 23], 200);
          }
          return http.Response('{"eTag":"graph-etag-redirect"}', 200);
        }),
      );

      final object = await store.read('snotee-sync/manifest.json');

      expect(object!.bytes, [21, 22, 23]);
      expect(object.revision, 'graph-etag-redirect');
      expect(header(requests[1].headers, 'Authorization'), 'Bearer graph-token');
      expect(
        requests[2].headers.keys.any((key) => key.toLowerCase() == 'authorization'),
        isFalse,
      );
      await store.close();
    });

    test('OneDrive reads metadata revision and then content', () async {
      var contentRequested = false;
      final store = OneDriveObjectStore(
        accessToken: 'graph-token',
        client: MockClient((request) async {
          if (request.url.path.endsWith('/content')) {
            contentRequested = true;
            return http.Response.bytes([10, 11], 200);
          }
          return http.Response('{"eTag":"graph-etag-2"}', 200);
        }),
      );

      final object = await store.read('snotee-sync/manifest.json');

      expect(contentRequested, true);
      expect(object!.revision, 'graph-etag-2');
      expect(object.bytes, [10, 11]);
      await store.close();
    });
  });
}
