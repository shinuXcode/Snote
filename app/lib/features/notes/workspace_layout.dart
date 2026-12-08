import 'package:flutter/foundation.dart';

/// Chooses the notebook's master-detail layout from the current window width.
///
/// Android/iOS use a split workspace only when both panes can remain usable.
/// Reading MediaQuery constraints at the call site makes this respond to
/// rotation, fold/unfold and Android multi-window split-screen resizing.
bool usesSplitNoteWorkspace({
  required TargetPlatform platform,
  required double width,
}) {
  final touchPlatform =
      platform == TargetPlatform.android || platform == TargetPlatform.iOS;
  final minimumWidth = touchPlatform ? 780.0 : 1120.0;
  return width >= minimumWidth;
}
