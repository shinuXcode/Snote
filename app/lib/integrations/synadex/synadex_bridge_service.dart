import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_version.dart';
import 'synadex_bridge_request.dart';

class SnoteeBridgeService extends ChangeNotifier {
  SnoteeBridgeService._();

  static final SnoteeBridgeService instance = SnoteeBridgeService._();
  static const String _connectionKey = 'integration.synadex.bridge.v1.connected';
  static const int _maxPendingRequests = 8;
  static const int _maxRememberedStates = 128;
  static const int _maxCallbackPayloadChars = 3500;

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final Queue<SynadexBridgeRequest> _pending = Queue<SynadexBridgeRequest>();
  final LinkedHashSet<String> _seenStates = LinkedHashSet<String>();
  StreamSubscription<Uri>? _subscription;
  bool _initialized = false;

  bool get hasPendingRequests => _pending.isNotEmpty;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;
    try {
      _subscription = AppLinks().uriLinkStream.listen(
        _acceptUri,
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('[Snotee][Bridge] incoming link stream failed: $error\n$stackTrace');
        },
      );
    } catch (error, stackTrace) {
      debugPrint('[Snotee][Bridge] could not start link listener: $error\n$stackTrace');
    }
  }

  void _acceptUri(Uri uri) {
    final request = SynadexBridgeRequest.tryParse(uri);
    if (request == null) {
      debugPrint('[Snotee][Bridge] ignored an unsupported or malformed link.');
      return;
    }
    if (_seenStates.contains(request.state)) {
      debugPrint('[Snotee][Bridge] ignored a repeated request state.');
      return;
    }
    if (_pending.length >= _maxPendingRequests) {
      debugPrint('[Snotee][Bridge] request queue is full; ignored a new request.');
      return;
    }
    _seenStates.add(request.state);
    if (_seenStates.length > _maxRememberedStates) {
      _seenStates.remove(_seenStates.first);
    }
    _pending.addLast(request);
    notifyListeners();
  }

  SynadexBridgeRequest? takePendingRequest() =>
      _pending.isEmpty ? null : _pending.removeFirst();

  Future<bool> isSynadexConnected() async {
    try {
      return await _secureStorage.read(key: _connectionKey) == '1';
    } catch (error) {
      debugPrint('[Snotee][Bridge] could not read connection state: $error');
      return false;
    }
  }

  Future<void> setSynadexConnected(bool connected) async {
    if (connected) {
      await _secureStorage.write(key: _connectionKey, value: '1');
    } else {
      await _secureStorage.delete(key: _connectionKey);
    }
    notifyListeners();
  }

  Future<bool> respond(
    SynadexBridgeRequest request, {
    required String status,
    String? noteId,
    String? reason,
    Map<String, Object?>? payload,
  }) async {
    final response = <String, String>{
      'client': 'snotee',
      'action': _actionName(request.action),
      'status': status,
      'state': request.state,
      'bridgeVersion': '1',
      'snoteeVersion': snoteVersionLabel,
    };
    if (noteId != null) response['noteId'] = noteId;
    if (reason != null) response['reason'] = reason;

    if (payload != null) {
      final encoded = base64Url
          .encode(utf8.encode(jsonEncode(payload)))
          .replaceAll('=', '');
      if (encoded.length > _maxCallbackPayloadChars) {
        response['status'] = 'payload-too-large';
        response['reason'] = 'Use a smaller page size or export the note package.';
      } else {
        response['dataEncoding'] = 'base64url-json';
        response['data'] = encoded;
      }
    }

    try {
      final callback = request.callback.replace(queryParameters: response);
      if (callback.toString().length > 4096) return false;
      return await launchUrl(callback, mode: LaunchMode.externalApplication);
    } catch (error) {
      debugPrint('[Snotee][Bridge] could not return to Synadex: $error');
      return false;
    }
  }

  String _actionName(SynadexBridgeAction action) => switch (action) {
        SynadexBridgeAction.connect => 'connect',
        SynadexBridgeAction.capabilities => 'capabilities',
        SynadexBridgeAction.listNotes => 'list-notes',
        SynadexBridgeAction.searchNotes => 'search-notes',
        SynadexBridgeAction.getNote => 'get-note',
        SynadexBridgeAction.createNote => 'create-note',
        SynadexBridgeAction.openNote => 'open-note',
        SynadexBridgeAction.exportNote => 'export-note',
        SynadexBridgeAction.importPackage => 'import-package',
      };
}
