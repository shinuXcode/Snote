import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snote/features/notes/workspace_layout.dart';

void main() {
  group('usesSplitNoteWorkspace', () {
    test('Android portrait stays focused; landscape tablet uses master-detail at 960px', () {
      expect(
        usesSplitNoteWorkspace(platform: TargetPlatform.android, width: 959),
        isFalse,
      );
      expect(
        usesSplitNoteWorkspace(platform: TargetPlatform.android, width: 1440),
        isTrue,
      );
      expect(
        usesSplitNoteWorkspace(platform: TargetPlatform.android, width: 1536),
        isTrue,
      );
    });

    test('iPad-sized layouts use master-detail when both panes fit', () {
      expect(
        usesSplitNoteWorkspace(platform: TargetPlatform.iOS, width: 779),
        isFalse,
      );
      expect(
        usesSplitNoteWorkspace(platform: TargetPlatform.iOS, width: 1440),
        isTrue,
      );
    });

    test('wide desktop layouts retain the split workspace', () {
      expect(
        usesSplitNoteWorkspace(platform: TargetPlatform.windows, width: 1536),
        isTrue,
      );
      expect(
        usesSplitNoteWorkspace(platform: TargetPlatform.linux, width: 1200),
        isTrue,
      );
    });

    test('narrow desktop layouts use focused editor navigation', () {
      expect(
        usesSplitNoteWorkspace(platform: TargetPlatform.windows, width: 1119),
        isFalse,
      );
    });
  });
}
