import 'dart:async';
import 'package:flutter/material.dart';

import '../../core/settings/app_settings.dart';
import '../../data/cloud/cloud_storage_adapters.dart';
import '../../data/cloud/cloud_sync_engine.dart';
import '../../data/cloud/webdav_client.dart';
import '../../data/cloud/webdav_settings_store.dart';
import '../../data/local/notebook_transfer_service.dart';
import '../../data/local/note_repository.dart';

class CloudStoragePage extends StatefulWidget {
  const CloudStoragePage({super.key});
  @override
  State<CloudStoragePage> createState() => _CloudStoragePageState();
}

class _CloudStoragePageState extends State<CloudStoragePage> {
  final _webDav = WebDavSettingsStore();
  final _tokens = CloudProviderTokenStore();
  final _url = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _folder = TextEditingController(text: 'Snotee');
  final _accessToken = TextEditingController();
  String _provider = 'webdav';
  bool _loading = true;
  bool _busy = false;
  bool _saved = false;
  bool _autoSync = false;
  bool _rememberSyncPassword = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _provider = await _tokens.readProvider();
      if (!const {'webdav', 'google_drive', 'dropbox', 'onedrive'}.contains(_provider)) {
        _provider = 'webdav';
      }
      if (_provider == 'webdav') {
        final config = await _webDav.read();
        if (config != null) {
          _url.text = config.url;
          _username.text = config.username;
          _password.text = config.appPassword;
          _folder.text = config.folder;
          _saved = true;
        }
      } else {
        _accessToken.text = await _tokens.read(_provider) ?? '';
        _saved = _accessToken.text.isNotEmpty;
      }
      _autoSync = SnoteSettings.instance.getBool('byocAutoSync');
      _rememberSyncPassword = (await _tokens.readSyncPassword())?.isNotEmpty == true;
    } catch (error) {
      _status = 'Could not read saved cloud settings: $error';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _url.dispose();
    _username.dispose();
    _password.dispose();
    _folder.dispose();
    _accessToken.dispose();
    super.dispose();
  }

  Future<WebDavConfiguration> _webDavConfiguration() async {
    final uri = Uri.tryParse(_url.text.trim());
    final localHttp = uri != null && uri.scheme == 'http' &&
        (uri.host == 'localhost' || uri.host == '127.0.0.1' || uri.host == '::1');
    if (uri == null || !uri.hasAuthority || (uri.scheme != 'https' && !localHttp)) {
      throw const FormatException('Enter a valid HTTPS WebDAV URL.');
    }
    if (_username.text.trim().isEmpty || _password.text.isEmpty) {
      throw const FormatException('Enter your WebDAV username and app password.');
    }
    final folder = _folder.text.trim().split('/').where((part) =>
        part.isNotEmpty && part != '.' && part != '..').join('/');
    if (folder.isEmpty) throw const FormatException('Enter a cloud folder name.');
    return WebDavConfiguration(
      url: uri.toString(),
      username: _username.text.trim(),
      appPassword: _password.text,
      folder: folder,
    );
  }

  Future<CloudObjectStore> _createStore(String provider) async {
    if (provider == 'webdav') {
      final config = await _webDavConfiguration();
      final base = Uri.parse(config.url);
      return WebDavObjectStore(
        WebDavClient(
          serverUri: base,
          username: config.username,
          appPassword: config.appPassword,
        ),
        prefix: config.folder,
      );
    }
    final token = _accessToken.text.trim();
    if (token.isEmpty) throw const FormatException('Paste a provider OAuth access token.');
    await _tokens.save(provider, token);
    switch (provider) {
      case 'google_drive':
        return GoogleDriveObjectStore(accessToken: token);
      case 'dropbox':
        return DropboxObjectStore(accessToken: token);
      case 'onedrive':
        return OneDriveObjectStore(accessToken: token);
      default:
        throw StateError('Unsupported cloud provider.');
    }
  }

  Future<void> _closeStore(CloudObjectStore? store) async {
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

  Future<void> _saveAndTest() async {
    setState(() { _busy = true; _status = null; });
    CloudObjectStore? store;
    try {
      await _tokens.saveProvider(_provider);
      if (_provider == 'webdav') {
        final config = await _webDavConfiguration();
        await _webDav.save(
          url: config.url,
          username: config.username,
          appPassword: config.appPassword,
          folder: config.folder,
        );
      }
      store = await _createStore(_provider);
      if (store is WebDavObjectStore) await store.client.testConnection();
      await store.read('snotee-sync/manifest.json');
      if (mounted) setState(() {
        _saved = true;
        _status = _provider == 'webdav'
            ? 'WebDAV connected. Credentials are stored securely on this device.'
            : 'Provider token accepted. It is stored in device secure storage.';
      });
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    } finally {
      await _closeStore(store);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askVaultPassword({
    required bool restoring,
    bool syncing = false,
  }) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(syncing
            ? 'Unlock your sync vault'
            : restoring ? 'Unlock cloud backup' : 'Encrypt cloud backup'),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          decoration: InputDecoration(
            labelText: syncing ? 'Sync encryption password' : 'Backup encryption password',
            helperText: 'Use the same password on every device. Snotee cannot recover it.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text(syncing ? 'Start sync' : restoring ? 'Unlock backup' : 'Encrypt and upload'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return null;
    if (result.length < 8) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Use at least 8 characters for the encryption password.')),
      );
      return null;
    }
    return result;
  }

  Future<void> _syncNow() async {
    final vaultPassword = await _askVaultPassword(restoring: false, syncing: true);
    if (vaultPassword == null || !mounted) return;
    setState(() { _busy = true; _status = 'Comparing local notes with the cloud vault…'; });
    CloudObjectStore? store;
    try {
      store = await _createStore(_provider);
      final report = await CloudSyncEngine(
        store: store,
        storageKey: _provider,
      ).sync(password: vaultPassword);
      if (_rememberSyncPassword) {
        await _tokens.saveSyncPassword(vaultPassword);
      } else {
        await _tokens.clearSyncPassword();
      }
      if (mounted) setState(() {
        _saved = true;
        _status = 'Sync complete: ' +
            report.uploaded.toString() + ' uploaded, ' +
            report.downloaded.toString() + ' downloaded, ' +
            report.conflicts.toString() + ' conflict copies preserved, ' +
            report.unchanged.toString() + ' unchanged.';
      });
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    } finally {
      await _closeStore(store);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _transfer({required bool restoring}) async {
    final vaultPassword = await _askVaultPassword(restoring: restoring);
    if (vaultPassword == null || !mounted) return;
    setState(() {
      _busy = true;
      _status = restoring ? 'Downloading encrypted backup…' : 'Preparing encrypted backup…';
    });
    WebDavClient? client;
    try {
      final config = await _webDavConfiguration();
      client = _webDav.createClient(config);
      await client.testConnection();
      final remotePath = config.folder + '/snotee-vault.snote';
      final transfer = NotebookTransferService(NoteRepository());
      if (restoring) {
        final bytes = await client.download(remotePath);
        final count = await transfer.importEncryptedArchiveBytes(bytes, password: vaultPassword);
        if (mounted) setState(() =>
            _status = 'Imported $count note(s) as copies. Existing local notes were not overwritten.');
      } else {
        final bytes = await transfer.exportEncryptedArchiveBytes(password: vaultPassword);
        try {
          final previous = await client.download(remotePath);
          final historyPath = config.folder +
              '/history/snotee-vault-' +
              DateTime.now().toUtc().microsecondsSinceEpoch.toString() +
              '.snote';
          await client.upload(historyPath, previous);
        } on WebDavException catch (error) {
          if (error.statusCode != 404) rethrow;
        }
        await client.upload(remotePath, bytes);
        if (mounted) setState(() => _status = 'Encrypted notebook backup uploaded. Previous snapshot preserved when present.');
      }
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    } finally {
      await client?.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Disconnect cloud storage?'),
        content: const Text('This removes saved provider credentials from this device. It does not delete local notes or remote backups.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Disconnect')),
        ],
      ),
    );
    if (confirmed != true) return;
    if (_provider == 'webdav') {
      await _webDav.clear();
    } else {
      await _tokens.clear(_provider);
    }
    await _tokens.clearSyncPassword();
    await SnoteSettings.instance.setBool('byocAutoSync', false);
    _url.clear();
    _username.clear();
    _password.clear();
    _accessToken.clear();
    _folder.text = 'Snotee';
    if (mounted) setState(() {
      _saved = false;
      _autoSync = false;
      _rememberSyncPassword = false;
      _status = 'Cloud storage disconnected. Local notes are unchanged.';
    });
  }

  Future<void> _setAutoSync(bool value) async {
    final savedPassword = await _tokens.readSyncPassword();
    if (value && (!_rememberSyncPassword || savedPassword == null || savedPassword.isEmpty)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enable “Remember sync password” and run one sync before automatic sync.')),
      );
      return;
    }
    await SnoteSettings.instance.setBool('byocAutoSync', value);
    if (mounted) setState(() => _autoSync = value);
  }

  Future<void> _setRememberPassword(bool value) async {
    setState(() => _rememberSyncPassword = value);
    if (!value) await _tokens.clearSyncPassword();
  }

  Widget _field(TextEditingController controller, String label, {
    String? hint, String? helper, bool obscure = false, TextInputType? keyboardType,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      autocorrect: false,
      enableSuggestions: !obscure,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  Future<void> _selectProvider(String value) async {
    if (_busy || value == _provider) return;
    setState(() {
      _provider = value;
      _saved = false;
      _status = null;
    });
    await _tokens.saveProvider(value);
    if (value != 'webdav') {
      _accessToken.text = await _tokens.read(value) ?? '';
    }
    if (mounted) setState(() {});
  }

  Widget _providerChoice(String value, String label, IconData icon) {
    final selected = _provider == value;
    final colors = Theme.of(context).colorScheme;
    return Theme(
      data: Theme.of(context).copyWith(
        splashFactory: NoSplash.splashFactory,
      ),
      child: ChoiceChip(
        avatar: Icon(icon, size: 18),
        label: Text(label),
        selected: selected,
        onSelected: _busy ? null : (_) => unawaited(_selectProvider(value)),
        selectedColor: colors.surfaceContainerHighest,
        backgroundColor: colors.surface,
        showCheckmark: true,
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
          width: selected ? 1.5 : 1,
        ),
        labelStyle: TextStyle(
          color: selected ? colors.primary : colors.onSurface,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isWebDav = _provider == 'webdav';
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Cloud storage', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            Text('Bring your own cloud', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Chip(
              avatar: Icon(
                _saved ? Icons.cloud_done_rounded : Icons.cloud_off_outlined,
                size: 16,
              ),
              label: Text(_saved ? 'Connected' : 'Not connected'),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Icon(Icons.cloud_outlined, size: 44, color: colors.primary),
                    const SizedBox(height: 8),
                    Text('Bring your own cloud', textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 6),
                    const Text(
                      'Your notebooks always stay on this device first. Connect a cloud provider only when you want encrypted backup and cross-device sync. Disconnecting never deletes local notes.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    Card(child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Storage provider', style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _providerChoice('webdav', 'Nextcloud / WebDAV', Icons.cloud_outlined),
                            _providerChoice('google_drive', 'Google Drive', Icons.add_to_drive_rounded),
                            _providerChoice('dropbox', 'Dropbox', Icons.inventory_2_outlined),
                            _providerChoice('onedrive', 'OneDrive', Icons.cloud_queue_rounded),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (isWebDav) ...[
                          _field(_url, 'WebDAV server URL',
                              hint: 'https://cloud.example.com/remote.php/dav/files/username/',
                              helper: 'Use HTTPS and a provider-generated app password.',
                              keyboardType: TextInputType.url),
                          _field(_username, 'Username'),
                          _field(_password, 'Provider app password', obscure: true),
                          _field(_folder, 'Snotee folder', hint: 'Snotee'),
                        ] else ...[
                          _field(
                            _accessToken,
                            'OAuth access token',
                            obscure: true,
                            helper: _provider == 'google_drive'
                                ? 'Google Drive scope: drive.appdata'
                                : _provider == 'dropbox'
                                    ? 'Dropbox scopes: files.content.read, files.content.write, files.metadata.read'
                                    : 'Microsoft Graph delegated scope: Files.ReadWrite',
                          ),
                          const Text(
                            'Create an OAuth app with the provider, obtain an access token with the listed scope, then paste it here. Tokens can expire; replace them when the provider revokes or expires them. Snotee stores the token in device secure storage.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
                        const SizedBox(height: 12),
                        SizedBox(width: double.infinity, child: FilledButton.icon(
                          onPressed: _busy ? null : _saveAndTest,
                          icon: const Icon(Icons.link_rounded),
                          label: Text(_saved ? 'Test connection' : 'Connect and save'),
                        )),
                        if (_saved) ...[
                          const SizedBox(height: 8),
                          SizedBox(width: double.infinity, child: OutlinedButton.icon(
                            onPressed: _busy ? null : _disconnect,
                            icon: const Icon(Icons.link_off_rounded),
                            label: const Text('Disconnect this device'),
                          )),
                        ],
                      ]),
                    )),
                    Card(child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Row(children: [
                          Icon(Icons.sync_rounded),
                          SizedBox(width: 8),
                          Text('Cross-device sync', style: TextStyle(fontWeight: FontWeight.w800)),
                        ]),
                        const SizedBox(height: 6),
                        const Text(
                          'Sync uses encrypted, immutable note snapshots and a revision-checked cloud manifest. If two devices edit the same note, both versions are preserved and the remote version is imported as a conflict copy instead of silently overwriting work.',
                        ),
                        const SizedBox(height: 10),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Remember sync password on this device'),
                          subtitle: const Text('Stored in Android / OS secure storage so automatic sync can run without asking each time.'),
                          value: _rememberSyncPassword,
                          onChanged: _busy ? null : _setRememberPassword,
                        ),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Automatically sync after edits and when reopening the app'),
                          subtitle: const Text('Requires a tested provider connection and a saved vault password. Runs only when network access is available.'),
                          value: _autoSync,
                          onChanged: _busy || !_saved ? null : _setAutoSync,
                        ),
                        SizedBox(width: double.infinity, child: FilledButton.icon(
                          onPressed: _busy || !_saved ? null : _syncNow,
                          icon: const Icon(Icons.sync_rounded),
                          label: const Text('Sync now'),
                        )),
                        const SizedBox(height: 6),
                        const Text(
                          'Use the same encryption password on every device. Conflicting edits become separate conflict copies. Deletions and live collaborative editing are not synchronized in this milestone.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ]),
                    )),
                    if (isWebDav) Card(child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Manual encrypted backup', style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        const Text('A portable full-notebook archive. Restore imports notes as copies and does not replace existing work.'),
                        const SizedBox(height: 12),
                        SizedBox(width: double.infinity, child: OutlinedButton.icon(
                          onPressed: _busy || !_saved ? null : () => _transfer(restoring: false),
                          icon: const Icon(Icons.cloud_upload_outlined),
                          label: const Text('Upload encrypted backup'),
                        )),
                        const SizedBox(height: 6),
                        SizedBox(width: double.infinity, child: OutlinedButton.icon(
                          onPressed: _busy || !_saved ? null : () => _transfer(restoring: true),
                          icon: const Icon(Icons.cloud_download_outlined),
                          label: const Text('Download and import backup'),
                        )),
                      ]),
                    )),
                    if (_busy) const LinearProgressIndicator(),
                    if (_status != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(_status!),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      'Security: remote WebDAV requires HTTPS. Notebook snapshots are encrypted with PBKDF2-HMAC-SHA256 and AES-256-GCM before upload. The cloud provider still sees file names, approximate sizes and access times. Snotee cannot recover your encryption password.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
