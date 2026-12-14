import 'package:flutter/material.dart';

import '../../data/cloud/webdav_client.dart';
import '../../data/cloud/webdav_settings_store.dart';
import '../../data/local/notebook_transfer_service.dart';
import '../../data/local/note_repository.dart';

/// BYOC milestone 1: encrypted manual backup/restore over WebDAV.
/// This page does not claim automatic multi-device synchronization.
class CloudStoragePage extends StatefulWidget {
  const CloudStoragePage({super.key});
  @override
  State<CloudStoragePage> createState() => _CloudStoragePageState();
}

class _CloudStoragePageState extends State<CloudStoragePage> {
  final _store = WebDavSettingsStore();
  final _url = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _folder = TextEditingController(text: 'Snotee');
  bool _loading = true;
  bool _busy = false;
  bool _saved = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final config = await _store.read();
      if (config != null) {
        _url.text = config.url;
        _username.text = config.username;
        _password.text = config.appPassword;
        _folder.text = config.folder;
        _saved = true;
      }
    } catch (error) {
      _status = 'Could not read saved cloud credentials: $error';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _url.dispose();
    _username.dispose();
    _password.dispose();
    _folder.dispose();
    super.dispose();
  }

  Future<WebDavConfiguration> _configuration() async {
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

  Future<void> _saveAndTest() async {
    setState(() { _busy = true; _status = null; });
    try {
      final config = await _configuration();
      final client = _store.createClient(config);
      try {
        await client.testConnection();
      } finally {
        await client.close();
      }
      await _store.save(
        url: config.url,
        username: config.username,
        appPassword: config.appPassword,
        folder: config.folder,
      );
      if (mounted) setState(() {
        _saved = true;
        _status = 'Connected. Credentials are stored in secure device storage.';
      });
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askVaultPassword({required bool restoring}) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(restoring ? 'Unlock cloud backup' : 'Encrypt cloud backup'),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Backup encryption password',
            helperText: 'Use the same password on every device. Snotee cannot recover it.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text(restoring ? 'Unlock backup' : 'Encrypt and upload'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return null;
    if (result.length < 8) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Use at least 8 characters for the backup password.')),
      );
      return null;
    }
    return result;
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
      final config = await _configuration();
      client = _store.createClient(config);
      await client.testConnection();
      final remotePath = config.folder + '/snotee-vault.snote';
      final transfer = NotebookTransferService(NoteRepository());
      if (restoring) {
        final bytes = await client.download(remotePath);
        if (!mounted) return;
        setState(() => _status = 'Decrypting and importing backup…');
        final count = await transfer.importEncryptedArchiveBytes(bytes, password: vaultPassword);
        if (mounted) setState(() =>
            _status = 'Imported $count note(s) as copies. Existing local notes were not overwritten.');
      } else {
        final bytes = await transfer.exportEncryptedArchiveBytes(password: vaultPassword);
        // Preserve the previous remote snapshot before replacing the current one.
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
        if (mounted) setState(() => _status = 'Encrypted notebook backup uploaded. The previous cloud snapshot was preserved when one existed.');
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
        content: const Text('This removes the saved WebDAV connection from this device. It does not delete local notes or files already stored in your cloud account.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Disconnect')),
        ],
      ),
    );
    if (confirmed != true) return;
    await _store.clear();
    _url.clear();
    _username.clear();
    _password.clear();
    _folder.text = 'Snotee';
    if (mounted) setState(() {
      _saved = false;
      _status = 'Cloud storage disconnected. Local notes are unchanged.';
    });
  }

  Widget _field(TextEditingController controller, String label, {
    String? hint, bool obscure = false, TextInputType? keyboardType,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      autocorrect: false,
      enableSuggestions: !obscure,
      decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Your Cloud Storage')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Icon(Icons.cloud_outlined, size: 48, color: colors.primary),
                    const SizedBox(height: 12),
                    Text('Bring your own cloud', textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    const Text(
                      'Connect Nextcloud, ownCloud or another WebDAV account. Files go directly from this app to the storage server you choose. Snotee does not host your notebooks.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    Card(child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('WebDAV connection', style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        _field(_url, 'WebDAV server URL',
                            hint: 'https://cloud.example.com/remote.php/dav/files/username/',
                            keyboardType: TextInputType.url),
                        _field(_username, 'Username'),
                        _field(_password, 'Provider app password', obscure: true),
                        _field(_folder, 'Snotee folder', hint: 'Snotee'),
                        SizedBox(width: double.infinity, child: FilledButton.icon(
                          onPressed: _busy ? null : _saveAndTest,
                          icon: const Icon(Icons.link_rounded),
                          label: Text(_saved ? 'Test and save connection' : 'Connect storage'),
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
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Encrypted cloud backup', style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        const Text(
                          'This first BYOC milestone provides manual encrypted backup and restore. It is not automatic multi-device sync yet. Restore imports notes as copies to protect existing work.',
                        ),
                        const SizedBox(height: 14),
                        SizedBox(width: double.infinity, child: FilledButton.icon(
                          onPressed: _busy || !_saved ? null : () => _transfer(restoring: false),
                          icon: const Icon(Icons.cloud_upload_outlined),
                          label: const Text('Upload encrypted backup'),
                        )),
                        const SizedBox(height: 8),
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
                      'Security: use HTTPS and a provider-generated app password. WebDAV credentials are stored using device secure storage. Notebook contents are encrypted with AES-256-GCM before upload. Snotee cannot recover your backup password.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
