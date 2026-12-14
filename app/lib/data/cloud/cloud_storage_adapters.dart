import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'webdav_client.dart';

class CloudObject {
  const CloudObject({required this.bytes, required this.revision});
  final Uint8List bytes;
  final String? revision;
}

class CloudRevisionConflict implements Exception {
  const CloudRevisionConflict([this.message = 'Cloud data changed on another device.']);
  final String message;
  @override
  String toString() => message;
}

/// Object storage contract used by the append-only Snotee sync journal.
abstract interface class CloudObjectStore {
  Future<CloudObject?> read(String path);
  Future<String?> write(
    String path,
    List<int> bytes, {
    String? expectedRevision,
    bool createOnly = false,
  });
}

class WebDavObjectStore implements CloudObjectStore {
  WebDavObjectStore(this.client, {this.prefix = ''});
  final WebDavClient client;
  final String prefix;

  String _path(String path) =>
      prefix.isEmpty ? path : '${prefix.split('/').where((part) => part.isNotEmpty).join('/')}/$path';

  @override
  Future<CloudObject?> read(String path) async {
    final file = await client.readFile(_path(path));
    if (file == null) return null;
    return CloudObject(bytes: file.bytes, revision: file.revision);
  }

  @override
  Future<String?> write(
    String path,
    List<int> bytes, {
    String? expectedRevision,
    bool createOnly = false,
  }) async {
    try {
      return await client.writeFile(
        _path(path),
        bytes,
        expectedRevision: expectedRevision,
        createOnly: createOnly,
      );
    } on WebDavException catch (error) {
      // Keep provider-specific HTTP failures inside the shared sync contract.
      // CloudSyncEngine relies on this type to safely reuse immutable snapshots
      // after an interrupted upload and to retry manifest revision conflicts.
      if (error.statusCode == 409 || error.statusCode == 412) {
        throw CloudRevisionConflict(error.message);
      }
      rethrow;
    }
  }
}

/// Google Drive appDataFolder adapter. Use an OAuth access token with the
/// drive.appdata scope. Files are private to this app's Drive data area.
class GoogleDriveObjectStore implements CloudObjectStore {
  GoogleDriveObjectStore({required this.accessToken, http.Client? client})
      : _client = client ?? http.Client();

  final String accessToken;
  final http.Client _client;
  static const _api = 'https://www.googleapis.com/drive/v3';
  static const _uploadApi = 'https://www.googleapis.com/upload/drive/v3';

  String _name(String path) =>
      'snotee_${base64Url.encode(utf8.encode(path)).replaceAll('=', '')}';

  Future<http.Response> _send(String method, Uri uri,
      {Map<String, String> headers = const {}, List<int>? body}) async {
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll({'Authorization': 'Bearer $accessToken'})
      ..headers.addAll(headers);
    if (body != null) request.bodyBytes = body;
    return http.Response.fromStream(
      await _client.send(request).timeout(const Duration(seconds: 30)),
    ).timeout(const Duration(seconds: 30));
  }

  String? _header(http.Response response, String name) {
    for (final entry in response.headers.entries) {
      if (entry.key.toLowerCase() == name.toLowerCase()) return entry.value;
    }
    return null;
  }

  Future<Map<String, dynamic>?> _find(String path) async {
    final name = _name(path);
    final q = "name = '$name' and 'appDataFolder' in parents and trashed = false";
    final uri = Uri.parse('$_api/files').replace(queryParameters: {
      'q': q,
      'spaces': 'appDataFolder',
      'pageSize': '2',
      'fields': 'files(id,name,version)',
    });
    final response = await _send('GET', uri);
    if (response.statusCode != 200) {
      throw StateError('Google Drive lookup failed (HTTP ${response.statusCode}).');
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final files = decoded['files'] as List? ?? const [];
    if (files.isEmpty) return null;
    if (files.length > 1) {
      throw StateError('Google Drive contains duplicate Snotee objects for this path. Sync is paused to avoid hiding either manifest; merge or remove the duplicate objects in the appDataFolder, then retry.');
    }
    final file = Map<String, dynamic>.from(files.first as Map);
    final id = file['id']?.toString();
    if (id == null) throw StateError('Google Drive returned a file without an ID.');
    final metadata = await _send(
      'GET',
      Uri.parse('$_api/files/$id').replace(queryParameters: {'fields': 'id,name,version'}),
    );
    if (metadata.statusCode != 200) {
      throw StateError('Google Drive metadata lookup failed (HTTP ${metadata.statusCode}).');
    }
    file['etag'] = _header(metadata, 'etag');
    return file;
  }

  @override
  Future<CloudObject?> read(String path) async {
    final file = await _find(path);
    if (file == null) return null;
    final id = file['id']?.toString();
    if (id == null) throw StateError('Google Drive returned a file without an ID.');
    final response = await _send(
      'GET',
      Uri.parse('$_api/files/$id').replace(queryParameters: {'alt': 'media'}),
    );
    if (response.statusCode != 200) {
      throw StateError('Google Drive download failed (HTTP ${response.statusCode}).');
    }
    final revision = _header(response, 'etag') ?? file['etag']?.toString();
    return CloudObject(bytes: Uint8List.fromList(response.bodyBytes), revision: revision);
  }

  @override
  Future<String?> write(
    String path,
    List<int> bytes, {
    String? expectedRevision,
    bool createOnly = false,
  }) async {
    final existing = await _find(path);
    if (createOnly && existing != null) throw const CloudRevisionConflict('The cloud object already exists.');
    if (expectedRevision != null &&
        (existing == null || existing['etag']?.toString() != expectedRevision)) {
      throw const CloudRevisionConflict();
    }
    if (existing != null) {
      final id = existing['id']?.toString();
      if (id == null) throw StateError('Google Drive returned a file without an ID.');
      final response = await _send(
        'PATCH',
        Uri.parse('$_uploadApi/files/$id').replace(queryParameters: {'uploadType': 'media'}),
        headers: {
          'Content-Type': 'application/octet-stream',
          if (expectedRevision != null) 'If-Match': expectedRevision,
        },
        body: bytes,
      );
      if (response.statusCode == 409 || response.statusCode == 412) {
        throw const CloudRevisionConflict();
      }
      if (response.statusCode != 200) {
        throw StateError('Google Drive upload failed (HTTP ${response.statusCode}).');
      }
      return _header(response, 'etag');
    }

    final boundary = 'snotee_${DateTime.now().microsecondsSinceEpoch}';
    final metadata = utf8.encode(
      '--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n'
      '${jsonEncode({'name': _name(path), 'parents': ['appDataFolder']})}\r\n'
      '--$boundary\r\nContent-Type: application/octet-stream\r\n\r\n',
    );
    final suffix = utf8.encode('\r\n--$boundary--');
    final body = <int>[...metadata, ...bytes, ...suffix];
    final response = await _send(
      'POST',
      Uri.parse('$_uploadApi/files').replace(queryParameters: {'uploadType': 'multipart', 'fields': 'id,name,version'}),
      headers: {
        'Content-Type': 'multipart/related; boundary=$boundary',
        if (createOnly) 'If-None-Match': '*',
      },
      body: body,
    );
    if (response.statusCode == 409 || response.statusCode == 412) {
      throw const CloudRevisionConflict();
    }
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw StateError('Google Drive create failed (HTTP ${response.statusCode}).');
    }
    return _header(response, 'etag');
  }

  Future<void> close() async => _client.close();
}

/// Dropbox API adapter. Use an OAuth token with files.content.read/write and
/// files.metadata.read scopes. The app folder is rooted at /Snotee.
class DropboxObjectStore implements CloudObjectStore {
  DropboxObjectStore({required this.accessToken, http.Client? client})
      : _client = client ?? http.Client();

  final String accessToken;
  final http.Client _client;
  static const _api = 'https://api.dropboxapi.com/2';
  static const _content = 'https://content.dropboxapi.com/2';

  String _path(String path) =>
      '/Snotee/${path.split('/').where((part) => part.isNotEmpty).map(Uri.encodeComponent).join('/')}';

  Future<http.Response> _send(String method, Uri uri,
      {Map<String, String> headers = const {}, List<int>? body}) async {
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll({'Authorization': 'Bearer $accessToken'})
      ..headers.addAll(headers);
    if (body != null) request.bodyBytes = body;
    return http.Response.fromStream(
      await _client.send(request).timeout(const Duration(seconds: 30)),
    ).timeout(const Duration(seconds: 30));
  }

  Future<void> _ensureParent(String path) async {
    final parts = path.split('/').where((part) => part.isNotEmpty).toList();
    if (parts.length < 2) return;
    var current = '';
    for (final part in parts.take(parts.length - 1)) {
      current = '$current/$part';
      final response = await _send(
        'POST',
        Uri.parse('$_api/files/create_folder_v2'),
        headers: const {'Content-Type': 'application/json'},
        body: utf8.encode(jsonEncode({'path': current, 'autorename': false})),
      );
      if (response.statusCode != 200 &&
          !(response.statusCode == 409 && response.body.contains('path/conflict'))) {
        throw StateError('Dropbox folder setup failed (HTTP ${response.statusCode}).');
      }
    }
  }

  @override
  Future<CloudObject?> read(String path) async {
    final response = await _send(
      'POST',
      Uri.parse('$_content/files/download'),
      headers: {'Dropbox-API-Arg': jsonEncode({'path': _path(path)})},
    );
    if (response.statusCode == 409 && response.body.contains('path/not_found')) return null;
    if (response.statusCode != 200) {
      throw StateError('Dropbox download failed (HTTP ${response.statusCode}).');
    }
    String? revision;
    for (final entry in response.headers.entries) {
      if (entry.key.toLowerCase() == 'dropbox-api-result') {
        try {
          revision = (jsonDecode(entry.value) as Map)['rev']?.toString();
        } catch (_) {}
      }
    }
    return CloudObject(bytes: Uint8List.fromList(response.bodyBytes), revision: revision);
  }

  @override
  Future<String?> write(
    String path,
    List<int> bytes, {
    String? expectedRevision,
    bool createOnly = false,
  }) async {
    final target = _path(path);
    await _ensureParent(target);
    final mode = expectedRevision != null
        ? {'.tag': 'update', 'update': expectedRevision}
        : createOnly
            ? {'.tag': 'add'}
            : {'.tag': 'overwrite'};
    final response = await _send(
      'POST',
      Uri.parse('$_content/files/upload'),
      headers: {
        'Content-Type': 'application/octet-stream',
        'Dropbox-API-Arg': jsonEncode({
          'path': target,
          'mode': mode,
          'autorename': false,
          'mute': true,
          'strict_conflict': true,
        }),
      },
      body: bytes,
    );
    if (response.statusCode == 409) throw const CloudRevisionConflict();
    if (response.statusCode != 200) {
      throw StateError('Dropbox upload failed (HTTP ${response.statusCode}).');
    }
    return (jsonDecode(response.body) as Map<String, dynamic>)['rev']?.toString();
  }

  Future<void> close() async => _client.close();
}

/// Microsoft OneDrive Graph adapter. Use a delegated OAuth token with
/// Files.ReadWrite and offline_access scopes. Objects live in /Apps/Snotee.
class OneDriveObjectStore implements CloudObjectStore {
  OneDriveObjectStore({required this.accessToken, http.Client? client})
      : _client = client ?? http.Client();

  final String accessToken;
  final http.Client _client;
  static const _api = 'https://graph.microsoft.com/v1.0/me/drive/special/approot';

  String _name(String path) =>
      'snotee_${base64Url.encode(utf8.encode(path)).replaceAll('=', '')}';

  Uri _itemUri(String path) => Uri.parse('$_api:/${_name(path)}:');

  Future<http.Response> _send(String method, Uri uri,
      {Map<String, String> headers = const {}, List<int>? body}) async {
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll({'Authorization': 'Bearer $accessToken'})
      ..headers.addAll(headers);
    if (body != null) request.bodyBytes = body;
    return http.Response.fromStream(
      await _client.send(request).timeout(const Duration(seconds: 30)),
    ).timeout(const Duration(seconds: 30));
  }


  String? _header(http.Response response, String name) {
    for (final entry in response.headers.entries) {
      if (entry.key.toLowerCase() == name.toLowerCase()) return entry.value;
    }
    return null;
  }

  /// Graph /content returns a pre-authenticated download URL. Follow it
  /// without forwarding the Graph bearer token to the CDN host.
  Future<http.Response> _sendPreauthenticatedDownload(Uri uri) async {
    var target = uri;
    for (var attempt = 0; attempt < 4; attempt++) {
      if (target.scheme != 'https') {
        throw StateError('OneDrive returned a non-HTTPS download redirect.');
      }
      final request = http.Request('GET', target)..followRedirects = false;
      final response = await http.Response.fromStream(
        await _client.send(request).timeout(const Duration(seconds: 30)),
      ).timeout(const Duration(seconds: 30));
      if (response.statusCode != 301 &&
          response.statusCode != 302 &&
          response.statusCode != 303 &&
          response.statusCode != 307 &&
          response.statusCode != 308) {
        return response;
      }
      final location = _header(response, 'location');
      if (location == null || location.isEmpty) {
        throw StateError('OneDrive download redirect did not include a Location header.');
      }
      target = target.resolve(location);
    }
    throw StateError('OneDrive returned too many download redirects.');
  }


  @override
  Future<CloudObject?> read(String path) async {
    final metadata = await _send('GET', _itemUri(path));
    if (metadata.statusCode == 404) return null;
    if (metadata.statusCode != 200) {
      throw StateError('OneDrive lookup failed (HTTP ${metadata.statusCode}).');
    }
    final item = jsonDecode(metadata.body) as Map<String, dynamic>;
    final contentUri = Uri.parse('${_itemUri(path).toString()}/content');
    final initialDownload = await _send('GET', contentUri);
    final response = initialDownload.statusCode == 301 ||
            initialDownload.statusCode == 302 ||
            initialDownload.statusCode == 303 ||
            initialDownload.statusCode == 307 ||
            initialDownload.statusCode == 308
        ? await _sendPreauthenticatedDownload(
            contentUri.resolve(_header(initialDownload, 'location') ?? ''),
          )
        : initialDownload;
    if (response.statusCode != 200) {
      throw StateError('OneDrive download failed (HTTP ${response.statusCode}).');
    }
    return CloudObject(
      bytes: Uint8List.fromList(response.bodyBytes),
      revision: item['eTag']?.toString(),
    );
  }

  @override
  Future<String?> write(
    String path,
    List<int> bytes, {
    String? expectedRevision,
    bool createOnly = false,
  }) async {
    final response = await _send(
      'PUT',
      Uri.parse('${_itemUri(path).toString()}/content'),
      headers: {
        'Content-Type': 'application/octet-stream',
        if (expectedRevision != null) 'If-Match': expectedRevision,
        if (createOnly) 'If-None-Match': '*',
      },
      body: bytes,
    );
    if (response.statusCode == 409 || response.statusCode == 412) {
      throw const CloudRevisionConflict();
    }
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw StateError('OneDrive upload failed (HTTP ${response.statusCode}).');
    }
    final item = jsonDecode(response.body) as Map<String, dynamic>;
    return item['eTag']?.toString();
  }

  Future<void> close() async => _client.close();
}

class CloudProviderTokenStore {
  CloudProviderTokenStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  Future<void> save(String provider, String token) =>
      _storage.write(key: 'byoc.token.$provider', value: token.trim());

  Future<String?> read(String provider) =>
      _storage.read(key: 'byoc.token.$provider');

  Future<void> clear(String provider) =>
      _storage.delete(key: 'byoc.token.$provider');

  Future<void> saveProvider(String provider) =>
      _storage.write(key: 'byoc.provider', value: provider);

  Future<String> readProvider() async =>
      await _storage.read(key: 'byoc.provider') ?? 'webdav';

  Future<void> clearProvider() => _storage.delete(key: 'byoc.provider');

  Future<void> saveSyncPassword(String password) =>
      _storage.write(key: 'byoc.sync.password', value: password);

  Future<String?> readSyncPassword() =>
      _storage.read(key: 'byoc.sync.password');

  Future<void> clearSyncPassword() =>
      _storage.delete(key: 'byoc.sync.password');
}
