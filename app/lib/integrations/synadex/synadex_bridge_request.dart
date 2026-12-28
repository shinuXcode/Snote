import 'package:flutter/foundation.dart';

enum SynadexBridgeAction {
  connect, capabilities, listNotes, searchNotes, getNote, createNote, openNote, exportNote, importPackage,
}

@immutable
class SynadexBridgeRequest {
  const SynadexBridgeRequest({
    required this.action, required this.state, required this.callback,
    this.noteId, this.title, this.query, this.limit = 5, this.offset = 0,
  });

  final SynadexBridgeAction action;
  final String state;
  final Uri callback;
  final String? noteId;
  final String? title;
  final String? query;
  final int limit;
  final int offset;

  static final RegExp _statePattern = RegExp(r'^[A-Za-z0-9_-]{16,128}$');
  static final RegExp _noteIdPattern = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  static SynadexBridgeRequest? tryParse(Uri uri) {
    if (uri.toString().length > 4096 ||
        uri.scheme != 'snotee' ||
        uri.authority != 'bridge' ||
        uri.pathSegments.length != 2 ||
        uri.pathSegments.first != 'v1' ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment) return null;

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
        callback.hasFragment) return null;

    int? readBoundedInt(String key, {required int fallback, required int max}) {
      final raw = query[key];
      if (raw == null) return fallback;
      final parsed = int.tryParse(raw);
      if (parsed == null || parsed < 0 || parsed > max) return null;
      return parsed;
    }

    final actionName = uri.pathSegments[1];
    switch (actionName) {
      case 'connect':
      case 'capabilities':
        if (!_hasOnlyKeys(query, const {'client', 'state', 'callback'})) return null;
        return SynadexBridgeRequest(
          action: actionName == 'connect'
              ? SynadexBridgeAction.connect
              : SynadexBridgeAction.capabilities,
          state: state, callback: callback,
        );
      case 'list-notes':
        if (!_hasOnlyKeys(query, const {'client', 'state', 'callback', 'limit', 'offset'})) return null;
        final limit = readBoundedInt('limit', fallback: 5, max: 5);
        final offset = readBoundedInt('offset', fallback: 0, max: 1000000);
        if (limit == null || limit < 1 || offset == null) return null;
        return SynadexBridgeRequest(
          action: SynadexBridgeAction.listNotes, state: state, callback: callback,
          limit: limit, offset: offset,
        );
      case 'search-notes':
        if (!_hasOnlyKeys(query, const {'client', 'state', 'callback', 'query', 'limit', 'offset'})) return null;
        final value = query['query']?.trim();
        final limit = readBoundedInt('limit', fallback: 5, max: 5);
        final offset = readBoundedInt('offset', fallback: 0, max: 1000000);
        if (value == null || value.isEmpty || value.length > 80 ||
            value.runes.any((character) => character < 32) ||
            limit == null || limit < 1 || offset == null) return null;
        return SynadexBridgeRequest(
          action: SynadexBridgeAction.searchNotes, state: state, callback: callback,
          query: value, limit: limit, offset: offset,
        );
      case 'get-note':
        if (!_hasOnlyKeys(query, const {'client', 'state', 'callback', 'noteId'})) return null;
        final noteId = query['noteId'] ?? '';
        if (!_noteIdPattern.hasMatch(noteId)) return null;
        return SynadexBridgeRequest(
          action: SynadexBridgeAction.getNote, state: state, callback: callback, noteId: noteId,
        );
      case 'create-note':
        if (!_hasOnlyKeys(query, const {'client', 'state', 'callback', 'title'})) return null;
        final title = query['title']?.trim();
        if (title != null && (title.isEmpty || title.length > 120 ||
            title.runes.any((character) => character < 32))) return null;
        return SynadexBridgeRequest(
          action: SynadexBridgeAction.createNote, state: state, callback: callback, title: title,
        );
      case 'open-note':
      case 'export-note':
        if (!_hasOnlyKeys(query, const {'client', 'state', 'callback', 'noteId'})) return null;
        final noteId = query['noteId'] ?? '';
        if (!_noteIdPattern.hasMatch(noteId)) return null;
        return SynadexBridgeRequest(
          action: actionName == 'open-note'
              ? SynadexBridgeAction.openNote
              : SynadexBridgeAction.exportNote,
          state: state, callback: callback, noteId: noteId,
        );
      case 'import-package':
        if (!_hasOnlyKeys(query, const {'client', 'state', 'callback'})) return null;
        return SynadexBridgeRequest(
          action: SynadexBridgeAction.importPackage, state: state, callback: callback,
        );
      default:
        return null;
    }
  }

  static bool _hasOnlyKeys(Map<String, String> query, Set<String> allowed) =>
      query.keys.every(allowed.contains);
}
