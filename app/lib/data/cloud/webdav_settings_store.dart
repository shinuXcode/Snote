import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'webdav_client.dart';

/// Stores provider credentials in the operating system's secure credential store.
class WebDavSettingsStore {
  WebDavSettingsStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _urlKey = 'byoc.webdav.url';
  static const _usernameKey = 'byoc.webdav.username';
  static const _passwordKey = 'byoc.webdav.app_password';
  static const _folderKey = 'byoc.webdav.folder';

  final FlutterSecureStorage _storage;

  Future<void> save({
    required String url,
    required String username,
    required String appPassword,
    required String folder,
  }) async {
    await _storage.write(key: _urlKey, value: url.trim());
    await _storage.write(key: _usernameKey, value: username.trim());
    await _storage.write(key: _passwordKey, value: appPassword);
    await _storage.write(key: _folderKey, value: _normalizeFolder(folder));
  }

  Future<WebDavConfiguration?> read() async {
    final url = await _storage.read(key: _urlKey);
    final username = await _storage.read(key: _usernameKey);
    final password = await _storage.read(key: _passwordKey);
    if (url == null || username == null || password == null ||
        url.isEmpty || username.isEmpty || password.isEmpty) {
      return null;
    }
    return WebDavConfiguration(
      url: url,
      username: username,
      appPassword: password,
      folder: _normalizeFolder(await _storage.read(key: _folderKey) ?? 'Snotee'),
    );
  }

  Future<void> clear() async {
    await _storage.delete(key: _urlKey);
    await _storage.delete(key: _usernameKey);
    await _storage.delete(key: _passwordKey);
    await _storage.delete(key: _folderKey);
  }

  static String _normalizeFolder(String value) => value
      .split('/')
      .where((part) => part.trim().isNotEmpty && part != '.' && part != '..')
      .join('/');

  WebDavClient createClient(WebDavConfiguration config) => WebDavClient(
        serverUri: Uri.parse(config.url),
        username: config.username,
        appPassword: config.appPassword,
      );
}

class WebDavConfiguration {
  const WebDavConfiguration({
    required this.url,
    required this.username,
    required this.appPassword,
    required this.folder,
  });

  final String url;
  final String username;
  final String appPassword;
  final String folder;
}
