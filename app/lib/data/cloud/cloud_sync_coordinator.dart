import 'package:flutter/foundation.dart';

import '../../core/settings/app_settings.dart';
import 'cloud_storage_adapters.dart';
import 'cloud_sync_engine.dart';
import 'webdav_settings_store.dart';

/// Debounced-by-guard automatic sync entry point used by editor saves and
/// app-resume events. Sync is opt-in and requires the user to save the vault
/// password in device secure storage.
class CloudSyncCoordinator {
  CloudSyncCoordinator._();
  static final instance = CloudSyncCoordinator._();

  final _tokens = CloudProviderTokenStore();
  bool _running = false;
  bool _rerunRequested = false;

  Future<CloudObjectStore> _createStore(String provider) async {
    if (provider == 'webdav') {
      final config = await WebDavSettingsStore().read();
      if (config == null) throw StateError('Connect your WebDAV storage first.');
      final base = Uri.parse(config.url);
      final segments = <String>[
        ...base.pathSegments.where((part) => part.isNotEmpty),
        ...config.folder.split('/').where((part) => part.isNotEmpty),
      ];
      final root = base.replace(pathSegments: segments);
      final client = WebDavSettingsStore().createClient(
        WebDavConfiguration(
          url: root.toString(),
          username: config.username,
          appPassword: config.appPassword,
          folder: config.folder,
        ),
      );
      return WebDavObjectStore(client);
    }

    final token = await _tokens.read(provider);
    if (token == null || token.isEmpty) {
      throw StateError('Add a valid $provider access token in Cloud Storage settings.');
    }
    switch (provider) {
      case 'google_drive':
        return GoogleDriveObjectStore(accessToken: token);
      case 'dropbox':
        return DropboxObjectStore(accessToken: token);
      case 'onedrive':
        return OneDriveObjectStore(accessToken: token);
      default:
        throw StateError('Unsupported cloud provider: $provider');
    }
  }

  Future<void> requestSync({String reason = 'local change'}) async {
    if (!SnoteSettings.instance.getBool('byocAutoSync')) return;
    if (_running) {
      _rerunRequested = true;
      return;
    }
    final password = await _tokens.readSyncPassword();
    if (password == null || password.isEmpty) return;
    _running = true;
    CloudObjectStore? store;
    try {
      final provider = await _tokens.readProvider();
      store = await _createStore(provider);
      final report = await CloudSyncEngine(
        store: store,
        storageKey: provider,
      ).sync(password: password);
      debugPrint(
        '[Snotee][CloudSync] $reason: uploaded=${report.uploaded}, '
        'downloaded=${report.downloaded}, conflicts=${report.conflicts}, '
        'unchanged=${report.unchanged}',
      );
    } catch (error, stack) {
      debugPrint('[Snotee][CloudSync] Automatic sync paused: $error');
      debugPrintStack(stackTrace: stack);
    } finally {
      await _close(store);
      _running = false;
      if (_rerunRequested) {
        _rerunRequested = false;
        await requestSync(reason: 'queued local changes');
      }
    }
  }

  Future<void> _close(CloudObjectStore? store) async {
    if (store is WebDavObjectStore) {
      await store.client.close();
    } else if (store is GoogleDriveObjectStore) {
      await store.close();
    } else if (store is DropboxObjectStore) {
      await store.close();
    } else if (store is OneDriveObjectStore) {
      await store.close();
    }
  }
}
