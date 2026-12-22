import 'dart:async';
import 'package:flutter/material.dart';

import '../features/notes/notes_home_page.dart';
import '../features/updates/release_notification_check.dart';

class AppEntry extends StatefulWidget {
  const AppEntry({super.key});

  @override
  State<AppEntry> createState() => _AppEntryState();
}

class _AppEntryState extends State<AppEntry> {
  @override
  void initState() {
    super.initState();
    // Best effort only: offline startup must remain immediate.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ReleaseNotificationCheck.run());
    });
  }

  @override
  Widget build(BuildContext context) => const NotesHomePage();
}
