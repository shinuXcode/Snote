import 'dart:async';

import 'package:flutter/material.dart';

import 'synadex_bridge_service.dart';

class SynadexBridgeSettingsTile extends StatefulWidget {
  const SynadexBridgeSettingsTile({super.key});

  @override
  State<SynadexBridgeSettingsTile> createState() =>
      _SynadexBridgeSettingsTileState();
}

class _SynadexBridgeSettingsTileState extends State<SynadexBridgeSettingsTile> {
  final _bridge = SnoteeBridgeService.instance;
  bool _connected = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _bridge.addListener(_refresh);
    unawaited(_load());
  }

  @override
  void dispose() {
    _bridge.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => unawaited(_load());

  Future<void> _load() async {
    final connected = await _bridge.isSynadexConnected();
    if (!mounted) return;
    setState(() {
      _connected = connected;
      _loading = false;
    });
  }

  Future<void> _disconnect() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Disconnect Synadex?'),
        content: const Text(
          'Synadex will no longer be allowed to request note actions until you connect it again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep connected'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
    if (accepted == true) {
      await _bridge.setSynadexConnected(false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Synadex disconnected.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
        leading: const Icon(Icons.hub_outlined),
        title: const Text('Synadex integration'),
        subtitle: Text(
          _loading
              ? 'Checking connection…'
              : _connected
                  ? 'Connected. Each note action still requires your approval.'
                  : 'Not connected. Start Connect Snotee from Synadex.',
        ),
        trailing: _loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : _connected
                ? TextButton(
                    onPressed: _disconnect,
                    child: const Text('Disconnect'),
                  )
                : const Icon(Icons.link_rounded),
        onTap: !_connected && !_loading
            ? () => showDialog<void>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('Connect from Synadex'),
                    content: const Text(
                      'Open Synadex, choose Connect Snotee, and approve the request here. Snotee does not expose note contents through the connection itself.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: const Text('Got it'),
                      ),
                    ],
                  ),
                )
            : null,
      );
}
