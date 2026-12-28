import 'package:flutter/foundation.dart';

enum SynadexBridgeAction { connect, createNote, openNote }

@immutable
class SynadexBridgeRequest {
  const SynadexBridgeRequest({
    required this.action,
    required this.state,
    required this.callback,
    this.noteId,
    this.title,
  });

  final SynadexBridgeAction action;
  final String state;
  final Uri callback;
  final String? noteId;
  final String? title;

  static final RegExp _statePattern = RegExp(r'^[A-Za-z0-9_-]{16,128}$');
  static final RegExp _noteIdPattern = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  static SynadexBridgeRequest? tryParse(Uri uri) {
    if (uri.scheme != 'snotee' ||
        uri.authority != 'bridge' ||
        uri.pathSegments.length != 2 ||
        uri.pathSegments.first != 'v1' ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment) {
      return null;
    }

    final values = uri.queryParametersAll;
    if (values.values.any((items) => items.length != 1)) return null;
    final query = uri.queryParameters;
    if (query['client'] != 'synadex') return null;

    final state = query['state'] ?? '';
    if (!_statePattern.hasMatch(state)) return null;

    final callback = Uri.tryParse(query['callback'] ?? '');
    if (callback == null ||
        callback.scheme != 'synadex' ||
        callback.authority != 'bridge' ||
        callback.path != '/v1/result' ||
        callback.userInfo.isNotEmpty ||
        callback.hasQuery ||
        callback.hasFragment) {
      return null;
    }

    final actionName = uri.pathSegments[1];
    switch (actionName) {
      case 'connect':
        if (!_hasOnlyKeys(query, const {'client', 'state', 'callback'})) return null;
        return SynadexBridgeRequest(
          action: SynadexBridgeAction.connect,
          state: state,
          callback: callback,
        );
      case 'create-note':
        if (!_hasOnlyKeys(query, const {'client', 'state', 'callback', 'title'})) {
          return null;
        }
        final title = query['title']?.trim();
        if (title != null &&
            (title.isEmpty ||
                title.length > 120 ||
                title.runes.any((character) => character < 32))) {
          return null;
        }
        return SynadexBridgeRequest(
          action: SynadexBridgeAction.createNote,
          state: state,
          callback: callback,
          title: title,
        );
      case 'open-note':
        if (!_hasOnlyKeys(query, const {'client', 'state', 'callback', 'noteId'})) {
          return null;
        }
        final noteId = query['noteId'] ?? '';
        if (!_noteIdPattern.hasMatch(noteId)) return null;
        return SynadexBridgeRequest(
          action: SynadexBridgeAction.openNote,
          state: state,
          callback: callback,
          noteId: noteId,
        );
      default:
        return null;
    }
  }

  static bool _hasOnlyKeys(Map<String, String> query, Set<String> allowed) =>
      query.keys.every(allowed.contains);
}
