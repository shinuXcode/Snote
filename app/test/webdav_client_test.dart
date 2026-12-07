import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:snote/data/cloud/webdav_client.dart';

void main() {
  group('WebDavClient', () {
    test('rejects non-HTTPS remote endpoints', () {
      expect(
        () => WebDavClient(
          serverUri: Uri.parse('http://cloud.example.com/dav/'),
          username: 'user',
          appPassword: 'app-password',
        ),
        throwsArgumentError,
      );
    });

    test('sends a depth-zero authenticated PROPFIND request', () async {
      late http.Request captured;
      final client = WebDavClient(
        serverUri: Uri.parse('https://cloud.example.com/remote.php/dav/files/user/'),
        username: 'alice',
        appPassword: 'secret-app-password',
        client: MockClient((request) async {
          captured = request;
          return http.Response('', 207);
        }),
      );

      await client.testConnection();

      expect(captured.method, 'PROPFIND');
      String header(String name) => captured.headers.entries
          .firstWhere((entry) => entry.key.toLowerCase() == name.toLowerCase())
          .value;
      expect(header('depth'), '0');
      expect(
        header('authorization'),
        'Basic ${base64Encode(utf8.encode('alice:secret-app-password'))}',
      );
      await client.close();
    });

    test('creates the folder and uploads encrypted file bytes', () async {
      final methods = <String>[];
      final client = WebDavClient(
        serverUri: Uri.parse('https://cloud.example.com/dav/'),
        username: 'alice',
        appPassword: 'secret',
        client: MockClient((request) async {
          methods.add(request.method);
          if (request.method == 'MKCOL') return http.Response('', 201);
          if (request.method == 'PUT') {
            expect(request.url.path, '/dav/Snotee/vault.snote');
            expect(request.bodyBytes, <int>[1, 2, 3, 4]);
            return http.Response('', 201);
          }
          return http.Response('', 405);
        }),
      );

      await client.upload('Snotee/vault.snote', <int>[1, 2, 3, 4]);

      expect(methods, <String>['MKCOL', 'PUT']);
      await client.close();
    });

    test('downloads bytes without attempting to decrypt them', () async {
      final client = WebDavClient(
        serverUri: Uri.parse('https://cloud.example.com/dav/'),
        username: 'alice',
        appPassword: 'secret',
        client: MockClient((request) async {
          expect(request.method, 'GET');
          return http.Response.bytes(<int>[9, 8, 7], 200);
        }),
      );

      expect(await client.download('Snotee/vault.snote'), <int>[9, 8, 7]);
      await client.close();
    });

    test('rejects path traversal', () async {
      final client = WebDavClient(
        serverUri: Uri.parse('https://cloud.example.com/dav/'),
        username: 'alice',
        appPassword: 'secret',
        client: MockClient((_) async => http.Response('', 200)),
      );

      expect(() => client.download('../private/file'), throwsArgumentError);
      await client.close();
    });

    test('reports missing cloud backup clearly', () async {
      final client = WebDavClient(
        serverUri: Uri.parse('https://cloud.example.com/dav/'),
        username: 'alice',
        appPassword: 'secret',
        client: MockClient((_) async => http.Response('', 404)),
      );

      expect(() => client.download('Snotee/vault.snote'), throwsA(isA<WebDavException>()));
      await client.close();
    });
  });
}
