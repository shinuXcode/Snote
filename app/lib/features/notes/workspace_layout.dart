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
  // Keep touch devices in the same focused notebook flow in landscape;
  // reserve the master-detail split for very wide tablet/desktop windows.
  final minimumWidth = touchPlatform ? 1440.0 : 1120.0;
  return width >= minimumWidth;
}
