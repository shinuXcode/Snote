import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Minimal WebDAV client for user-owned storage providers.
///
/// Credentials are sent only to the configured HTTPS origin. Plain HTTP is
/// allowed for localhost development only. Never include credentials in URLs.
class WebDavClient {
  WebDavClient({
    required this.serverUri,
    required this.username,
    required this.appPassword,
    http.Client? client,
  }) : _client = client ?? http.Client() {
    if (serverUri.scheme != 'https' && !(serverUri.scheme == 'http' && _isLoopback(serverUri.host))) {
      throw ArgumentError('WebDAV requires HTTPS except for localhost testing.');
    }
    if (serverUri.query.isNotEmpty || serverUri.fragment.isNotEmpty) {
      throw ArgumentError('Do not include a query or fragment in the WebDAV server URL.');
    }
    if (serverUri.userInfo.isNotEmpty) {
      throw ArgumentError('Do not put WebDAV credentials in the server URL.');
    }
    if (username.trim().isEmpty || appPassword.isEmpty) {
      throw ArgumentError('Enter your WebDAV username and app password.');
    }
  }

  final Uri serverUri;
  final String username;
  final String appPassword;
  final http.Client _client;

  static bool _isLoopback(String host) =>
      host == 'localhost' || host == '127.0.0.1' || host == '::1';

  Map<String, String> get _headers => <String, String>{
        'Authorization':
            'Basic ${base64Encode(utf8.encode('$username:$appPassword'))}',
      };

  Uri _resource(String relativePath) {
    final segments = <String>[
      ...serverUri.pathSegments.where((part) => part.isNotEmpty),
      ...relativePath.split('/').where((part) => part.isNotEmpty),
    ];
    return serverUri.replace(pathSegments: segments);
  }

  Future<http.Response> _send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    List<int>? body,
  }) async {
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll(_headers)
      ..headers.addAll(headers);
    if (body != null) request.bodyBytes = body;
    final streamed = await _client.send(request).timeout(const Duration(seconds: 30));
    return http.Response.fromStream(streamed).timeout(const Duration(seconds: 30));
  }

  Future<void> testConnection() async {
    final response = await _send(
      'PROPFIND',
      serverUri,
      headers: const {
        'Depth': '0',
        'Content-Type': 'application/xml; charset=utf-8',
      },
      body: utf8.encode(
        '<?xml version="1.0" encoding="utf-8"?>'
        '<d:propfind xmlns:d="DAV:"><d:prop><d:resourcetype/>'
        '</d:prop></d:propfind>',
      ),
    );
    if (response.statusCode != 207 && response.statusCode != 200) {
      throw WebDavException(
        'WebDAV connection failed (HTTP ${response.statusCode}). '
        'Check the server URL, username and app password.',
        response.statusCode,
      );
    }
  }

  Future<void> _ensureCollections(String directory) async {
    final parts = directory.split('/').where((part) => part.isNotEmpty);
    var current = '';
    for (final part in parts) {
      current = current.isEmpty ? part : '$current/$part';
      final response = await _send('MKCOL', _resource(current));
      if (response.statusCode != 201 &&
          response.statusCode != 405) {
        throw WebDavException(
          'Could not create the Snotee cloud folder (HTTP ${response.statusCode}).',
          response.statusCode,
        );
      }
    }
  }

  Future<void> upload(String relativePath, List<int> bytes) async {
    if (relativePath.trim().isEmpty || relativePath.split('/').contains('..')) {
      throw ArgumentError('Invalid WebDAV file path.');
    }
    final parts = relativePath.split('/').where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) throw ArgumentError('A file path is required.');
    if (parts.length > 1) {
      await _ensureCollections(parts.take(parts.length - 1).join('/'));
    }
    final response = await _send(
      'PUT',
      _resource(relativePath),
      headers: const {'Content-Type': 'application/octet-stream'},
      body: bytes,
    );
    if (response.statusCode != 200 &&
        response.statusCode != 201 &&
        response.statusCode != 204) {
      throw WebDavException(
        'Upload failed (HTTP ${response.statusCode}). Check the provider quota and folder permissions.',
        response.statusCode,
      );
    }
  }

  /// Reads a file and its server revision (ETag). A missing file returns null.
  Future<WebDavFile?> readFile(String relativePath) async {
    _validatePath(relativePath);
    final response = await _send('GET', _resource(relativePath));
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw WebDavException('WebDAV download failed (HTTP \${response.statusCode}).', response.statusCode);
    }
    return WebDavFile(
      bytes: Uint8List.fromList(response.bodyBytes),
      revision: response.headers['etag'],
    );
  }

  /// Writes a file using conditional HTTP headers to prevent lost updates.
  Future<String?> writeFile(
    String relativePath,
    List<int> bytes, {
    String? expectedRevision,
    bool createOnly = false,
  }) async {
    _validatePath(relativePath);
    if (expectedRevision != null && createOnly) {
      throw ArgumentError('Choose either an expected revision or create-only mode.');
    }
    final parts = relativePath.split('/').where((part) => part.isNotEmpty).toList();
    if (parts.length > 1) {
      await _ensureCollections(parts.take(parts.length - 1).join('/'));
    }
    final headers = <String, String>{
      'Content-Type': 'application/octet-stream',
      if (expectedRevision != null) 'If-Match': expectedRevision,
      // RFC 4918 uses the WebDAV If header for entity-tag conditions. Some
      // WebDAV servers ignore the HTTP If-Match header on PUT.
      if (expectedRevision != null) 'If': '([$expectedRevision])',
      if (createOnly) 'If-None-Match': '*',
    };
    final response = await _send(
      'PUT',
      _resource(relativePath),
      headers: headers,
      body: bytes,
    );
    if (response.statusCode == 409 || response.statusCode == 412) {
      throw WebDavException('The remote file changed on another device. Sync again to resolve the conflict.', response.statusCode);
    }
    if (response.statusCode != 200 && response.statusCode != 201 && response.statusCode != 204) {
      throw WebDavException('WebDAV upload failed (HTTP \${response.statusCode}).', response.statusCode);
    }
    return response.headers['etag'];
  }

  void _validatePath(String relativePath) {
    if (relativePath.trim().isEmpty ||
        relativePath.startsWith('/') ||
        relativePath.split('/').any((part) => part == '..' || part == '.')) {
      throw ArgumentError('Invalid WebDAV file path.');
    }
  }

  Future<Uint8List> download(String relativePath) async {
    if (relativePath.trim().isEmpty || relativePath.split('/').contains('..')) {
      throw ArgumentError('Invalid WebDAV file path.');
    }
    final response = await _send('GET', _resource(relativePath));
    if (response.statusCode != 200) {
      throw WebDavException(
        response.statusCode == 404
            ? 'No Snotee backup exists in this cloud folder yet.'
            : 'Download failed (HTTP ${response.statusCode}).',
        response.statusCode,
      );
    }
    if (response.bodyBytes.isEmpty) {
      throw const WebDavException('The cloud backup is empty.', 200);
    }
    return Uint8List.fromList(response.bodyBytes);
  }

  Future<void> close() async => _client.close();
}

class WebDavFile {
  const WebDavFile({required this.bytes, this.revision});

  final Uint8List bytes;
  final String? revision;
}

class WebDavException implements Exception {
  const WebDavException(this.message, this.statusCode);

  final String message;
  final int statusCode;

  @override
  String toString() => message;
}
