import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/config/app_version.dart';
import '../../data/local/notification_repository.dart';

// Shared version comparison for the update center and foreground checks.
ComparableVersion versionParts(String value) {
    final normalized = value.trim().replaceFirst(RegExp(r'^v'), '');
    final match = RegExp(
      r'^(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?(?:\+\d+)?$',
    ).firstMatch(normalized);
    if (match == null) {
      final parts = normalized
          .split('.')
          .map((part) => int.tryParse(RegExp(r'^\d+').firstMatch(part)?.group(0) ?? '') ?? 0)
          .toList();
      while (parts.length < 3) {
        parts.add(0);
      }
      return ComparableVersion(parts[0], parts[1], parts[2]);
    }
    final preRelease = match.group(4);
    final tokens = preRelease?.toLowerCase().split(RegExp(r'[.-]')) ?? const <String>[];
    final preReleaseName = tokens.isEmpty ? null : tokens.first;
    var preReleaseNumber = 0;
    for (final token in tokens.skip(1)) {
      final parsed = int.tryParse(token);
      if (parsed != null) {
        preReleaseNumber = parsed;
        break;
      }
    }
    return ComparableVersion(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
      preRelease: preReleaseName,
      preReleaseNumber: preReleaseNumber,
    );
  }


class ComparableVersion implements Comparable<ComparableVersion> {
  final int major;
  final int minor;
  final int patch;
  final String? preRelease;
  final int preReleaseNumber;

  const ComparableVersion(
    this.major,
    this.minor,
    this.patch, {
    this.preRelease,
    this.preReleaseNumber = 0,
  });

  int _stageRank(String? name) {
    if (name == null) return 4;
    switch (name) {
      case 'dev':
      case 'alpha':
        return 0;
      case 'beta':
        return 1;
      case 'rc':
        return 2;
      default:
        return 1;
    }
  }

  @override
  int compareTo(ComparableVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    final leftRank = _stageRank(preRelease);
    final rightRank = _stageRank(other.preRelease);
    if (leftRank != rightRank) return leftRank.compareTo(rightRank);
    if (preRelease == null || other.preRelease == null) return 0;
    if (preRelease != other.preRelease) {
      return preRelease!.compareTo(other.preRelease!);
    }
    return preReleaseNumber.compareTo(other.preReleaseNumber);
  }
}


class ReleaseNotificationCheck {
  static bool _running = false;
  static Future<void> run() async {
    if (_running) return;
    _running = true;
    try {
      final response = await http.get(Uri.parse('https://api.github.com/repos/shinuXcode/Snote/releases?per_page=30'), headers: const {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return;
      final data = jsonDecode(response.body);
      if (data is! List) return;
      final current = versionParts(snoteVersionName);
      final releases = data.whereType<Map>().where((r) => r['draft'] != true && (snoteVersionName.contains('-beta.') || r['prerelease'] != true) && r['tag_name'] is String).toList();
      releases.sort((a,b) => versionParts(b['tag_name'] as String).compareTo(versionParts(a['tag_name'] as String)));
      if (releases.isEmpty) return;
      final release = releases.first;
      final tag = (release['tag_name'] as String).replaceFirst(RegExp(r'^v'), '');
      if (versionParts(tag).compareTo(current) <= 0) return;
      await NotificationRepository().addOnce(id: 'release:$tag', category: 'release', title: 'Snotee $tag is available', body: 'A newer release is available from the official release page.', actionUrl: 'https://github.com/shinuXcode/Snote/releases');
    } catch (_) {
      // Offline or unavailable: never block startup or modify user notes.
    } finally { _running = false; }
  }
}
