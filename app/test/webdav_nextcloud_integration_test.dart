import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snote/data/cloud/webdav_client.dart';

void main() {
  final url = Platform.environment['SNOTEE_NEXTCLOUD_WEBDAV_URL'];
  final username = Platform.environment['SNOTEE_NEXTCLOUD_USERNAME'];
  final password = Platform.environment['SNOTEE_NEXTCLOUD_PASSWORD'];

  test(
    'real Nextcloud accepts authenticated WebDAV writes and conditional revisions',
    () async {
      final client = WebDavClient(
        serverUri: Uri.parse(url!),
        username: username!,
        appPassword: password!,
      );
      try {
        await client.testConnection();
        final path = 'snotee-ci-' + DateTime.now().microsecondsSinceEpoch.toString() + '/revision.txt';
        await client.writeFile(path, utf8.encode('first revision'), createOnly: true);

        final stored = await client.readFile(path);
        expect(stored, isNotNull);
        expect(utf8.decode(stored!.bytes), 'first revision');
        expect(stored.revision, isNotNull);

        await expectLater(
          client.writeFile(path, utf8.encode('must not replace an existing immutable snapshot'), createOnly: true),
          throwsA(isA<WebDavException>().having((error) => error.statusCode, 'statusCode', 412)),
        );

        final secondRevision = await client.writeFile(
          path,
          utf8.encode('second revision'),
          expectedRevision: stored.revision,
        );
        expect(secondRevision, isNotNull);

        await expectLater(
          client.writeFile(
            path,
            utf8.encode('stale writer must not win'),
            expectedRevision: stored.revision,
          ),
          throwsA(
            isA<WebDavException>().having((error) => error.statusCode, 'statusCode', 412),
          ),
        );

        final finalFile = await client.readFile(path);
        expect(utf8.decode(finalFile!.bytes), 'second revision');
      } finally {
        await client.close();
      }
    },
    skip: url == null || username == null || password == null,
  );
}
