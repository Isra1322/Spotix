import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Checks remote `version.json` on startup and enforces mandatory updates
/// when the installed app version is lower than `min_version`.
class UpdateChecker {
  UpdateChecker._();

  static const String _versionUrl =
      'https://raw.githubusercontent.com/Isra1322/Spotix/main/version.json';
  static const Duration _timeout = Duration(seconds: 6);
  static bool _hasChecked = false;

  static Future<void> checkForUpdate(BuildContext context) async {
    if (_hasChecked) return;
    _hasChecked = true;

    try {
      final response = await http.get(Uri.parse(_versionUrl)).timeout(_timeout);
      if (response.statusCode != 200) return;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return;

      final minVersion = (decoded['min_version'] as String?)?.trim() ?? '';
      final latestVersion =
          (decoded['latest_version'] as String?)?.trim() ?? '';
      final downloadUrl = (decoded['download_url'] as String?)?.trim() ?? '';
      final changelog = (decoded['changelog'] as String?)?.trim() ?? '';

      if (minVersion.isEmpty || downloadUrl.isEmpty) return;

      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version.trim();

      if (!_isVersionLower(currentVersion, minVersion)) return;
      if (!context.mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: Text(
              latestVersion.isNotEmpty
                  ? 'Actualización obligatoria (v$latestVersion)'
                  : 'Actualización obligatoria',
            ),
            content: SingleChildScrollView(
              child: Text(
                changelog.isNotEmpty
                    ? changelog
                    : 'Hay una nueva versión disponible de Blue Up. Actualiza para continuar.',
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: () async {
                  final uri = Uri.tryParse(downloadUrl);
                  if (uri != null) {
                    await launchUrl(
                      uri,
                      mode: LaunchMode.externalApplication,
                    );
                  }
                },
                child: const Text('Actualizar ahora'),
              ),
            ],
          ),
        ),
      );
    } catch (_) {
      // Silent failure when offline or if remote check fails.
    }
  }

  static bool _isVersionLower(String current, String minimum) {
    final currentParts = _parseVersionParts(current);
    final minimumParts = _parseVersionParts(minimum);
    final maxLen = currentParts.length > minimumParts.length
        ? currentParts.length
        : minimumParts.length;

    for (var i = 0; i < maxLen; i++) {
      final curr = i < currentParts.length ? currentParts[i] : 0;
      final min = i < minimumParts.length ? minimumParts[i] : 0;
      if (curr < min) return true;
      if (curr > min) return false;
    }
    return false;
  }

  static List<int> _parseVersionParts(String version) {
    final clean = version.split('+').first.split('-').first.trim();
    if (clean.isEmpty) return const [0];
    return clean
        .split('.')
        .map((part) => int.tryParse(part.trim()) ?? 0)
        .toList();
  }
}
