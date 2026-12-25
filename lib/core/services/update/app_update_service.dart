import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nexa_player/core/constants/app_constants.dart';
import 'package:nexa_player/core/constants/storage_keys.dart';
import 'package:nexa_player/shared/services/storage/storage_service.dart';

/// Outcome of checking GitHub Releases for a newer version of NEXA Player.
enum AppUpdateStatus {
  updateAvailable,
  upToDate,
  failed,
}

/// Metadata describing an available GitHub Release and its best APK download link.
@immutable
class AppReleaseInfo {
  const AppReleaseInfo({
    required this.version,
    required this.tagName,
    required this.releaseNotes,
    required this.releasePageUrl,
    required this.downloadUrl,
    this.assetName,
  });

  final String version;
  final String tagName;
  final String releaseNotes;
  final String releasePageUrl;
  final String downloadUrl;
  final String? assetName;
}

/// Result returned by [AppUpdateService.checkForUpdate].
@immutable
class AppUpdateCheckResult {
  const AppUpdateCheckResult({
    required this.status,
    this.release,
  });

  final AppUpdateStatus status;
  final AppReleaseInfo? release;
}

/// Permission-free update checker that queries GitHub Releases over HTTPS
/// and opens the matching APK download link in the device's browser.
///
/// Deliberately avoids `REQUEST_INSTALL_PACKAGES` and any extra Android
/// permissions or plugins so Google Play Protect scanning/install stays clean.
class AppUpdateService {
  AppUpdateService({
    IStorageService? storage,
    Future<String?> Function(Uri uri)? httpGet,
    Future<List<String>> Function()? getSupportedAbis,
    Future<bool> Function(String url)? openUrl,
    DateTime Function()? clock,
    this.currentVersion = AppConstants.appVersionName,
    this.checkInterval = const Duration(hours: 12),
  })  : _storage = storage,
        _httpGet = httpGet ?? _defaultHttpGet,
        _getSupportedAbis = getSupportedAbis ?? _defaultGetSupportedAbis,
        _openUrl = openUrl ?? openExternalUrl,
        _clock = clock ?? DateTime.now;

  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/AlirezaAbd-dev/NEXA-Player/releases/latest';
  static const String releasesPageUrl =
      'https://github.com/AlirezaAbd-dev/NEXA-Player/releases';
  static const MethodChannel _channel =
      MethodChannel('com.nexa.player/app_update');

  final IStorageService? _storage;
  final Future<String?> Function(Uri uri) _httpGet;
  final Future<List<String>> Function() _getSupportedAbis;
  final Future<bool> Function(String url) _openUrl;
  final DateTime Function() _clock;
  final String currentVersion;
  final Duration checkInterval;

  /// Strips leading `v`/`V`, build metadata (`+...`), and pre-release (`-...`).
  static String normalizeVersion(String raw) {
    var v = raw.trim();
    if (v.startsWith('v') || v.startsWith('V')) {
      v = v.substring(1);
    }
    final plusIdx = v.indexOf('+');
    if (plusIdx >= 0) {
      v = v.substring(0, plusIdx);
    }
    final dashIdx = v.indexOf('-');
    if (dashIdx >= 0) {
      v = v.substring(0, dashIdx);
    }
    return v.trim();
  }

  /// Returns `true` if [latestVersion] is strictly newer than [currentVersion].
  static bool isVersionNewer(String latestVersion, String currentVersion) {
    final latestParts = _parseVersionParts(normalizeVersion(latestVersion));
    final currentParts = _parseVersionParts(normalizeVersion(currentVersion));
    for (var i = 0; i < 3; i++) {
      if (latestParts[i] != currentParts[i]) {
        return latestParts[i] > currentParts[i];
      }
    }
    return false;
  }

  static List<int> _parseVersionParts(String normalized) {
    final segments = normalized.split('.');
    return List<int>.generate(3, (index) {
      if (index >= segments.length) return 0;
      return int.tryParse(segments[index].trim()) ?? 0;
    });
  }

  /// Picks the best APK asset URL matching [supportedAbis], falling back to
  /// universal `app-release.apk`, any `.apk`, or [fallbackHtmlUrl].
  static ({String url, String? assetName}) selectBestAsset(
    List<dynamic> assets,
    List<String> supportedAbis,
    String fallbackHtmlUrl,
  ) {
    final parsed = <({String name, String url})>[];
    for (final item in assets) {
      if (item is! Map) continue;
      final name = (item['name'] as String?)?.trim() ?? '';
      final url = (item['browser_download_url'] as String?)?.trim() ?? '';
      if (name.isEmpty || url.isEmpty) continue;
      parsed.add((name: name, url: url));
    }

    for (final abi in supportedAbis) {
      final targetName = 'app-${abi.trim().toLowerCase()}-release.apk';
      for (final asset in parsed) {
        if (asset.name.toLowerCase() == targetName) {
          return (url: asset.url, assetName: asset.name);
        }
      }
    }

    for (final asset in parsed) {
      if (asset.name.toLowerCase() == 'app-release.apk') {
        return (url: asset.url, assetName: asset.name);
      }
    }

    for (final asset in parsed) {
      if (asset.name.toLowerCase().endsWith('.apk')) {
        return (url: asset.url, assetName: asset.name);
      }
    }

    return (url: fallbackHtmlUrl, assetName: null);
  }

  static Future<String?> _defaultHttpGet(Uri uri) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'NEXA-Player/${AppConstants.appVersionName}',
      );
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );
      final response = await request.close();
      if (response.statusCode != 200) {
        return null;
      }
      return await response.transform(utf8.decoder).join();
    } catch (e) {
      debugPrint('AppUpdateService._defaultHttpGet error: $e');
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<List<String>> _defaultGetSupportedAbis() async {
    if (!Platform.isAndroid) return const [];
    try {
      final abis = await _channel.invokeListMethod<String>('getSupportedAbis');
      return abis ?? const [];
    } on MissingPluginException {
      return const [];
    } catch (e) {
      debugPrint('AppUpdateService._defaultGetSupportedAbis error: $e');
      return const [];
    }
  }

  /// Opens an `http://` or `https://` URL in the device's default browser
  /// without adding any Android permissions or external plugins.
  static Future<bool> openExternalUrl(String url) async {
    final trimmed = url.trim();
    if (!trimmed.startsWith('https://') && !trimmed.startsWith('http://')) {
      return false;
    }
    try {
      if (Platform.isAndroid) {
        final result = await _channel.invokeMethod<bool>(
          'openExternalUrl',
          {'url': trimmed},
        );
        return result ?? false;
      }
      if (Platform.isLinux) {
        await Process.start('xdg-open', [trimmed]);
        return true;
      }
      if (Platform.isMacOS) {
        await Process.start('open', [trimmed]);
        return true;
      }
      if (Platform.isWindows) {
        await Process.start('cmd', ['/c', 'start', '', trimmed]);
        return true;
      }
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('AppUpdateService.openExternalUrl error: $e');
    }
    return false;
  }

  /// Checks GitHub Releases for a newer version of NEXA Player.
  ///
  /// When [force] is `false`, respects [checkInterval] throttling and skips
  /// versions previously dismissed via [dismissVersion].
  Future<AppUpdateCheckResult> checkForUpdate({bool force = false}) async {
    final now = _clock();
    final storage = _storage;

    if (!force && storage != null) {
      final rawLast =
          storage.getString(StorageKeys.appUpdateLastCheckedMs).valueOrNull;
      final lastMs = rawLast != null ? int.tryParse(rawLast) : null;
      if (lastMs != null) {
        final elapsed = Duration(
          milliseconds: now.millisecondsSinceEpoch - lastMs,
        );
        if (elapsed >= Duration.zero && elapsed < checkInterval) {
          return const AppUpdateCheckResult(status: AppUpdateStatus.upToDate);
        }
      }
    }

    final bodyText = await _httpGet(Uri.parse(latestReleaseApiUrl));
    if (bodyText == null || bodyText.trim().isEmpty) {
      return const AppUpdateCheckResult(status: AppUpdateStatus.failed);
    }

    Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(bodyText);
      if (decoded is! Map<String, dynamic>) {
        return const AppUpdateCheckResult(status: AppUpdateStatus.failed);
      }
      json = decoded;
    } catch (_) {
      return const AppUpdateCheckResult(status: AppUpdateStatus.failed);
    }

    if (json['draft'] == true || json['prerelease'] == true) {
      return const AppUpdateCheckResult(status: AppUpdateStatus.upToDate);
    }

    if (storage != null) {
      await storage.setString(
        StorageKeys.appUpdateLastCheckedMs,
        now.millisecondsSinceEpoch.toString(),
      );
    }

    final tagName = (json['tag_name'] as String?)?.trim() ?? '';
    final version = normalizeVersion(tagName);
    if (version.isEmpty || !isVersionNewer(version, currentVersion)) {
      return const AppUpdateCheckResult(status: AppUpdateStatus.upToDate);
    }

    if (!force && storage != null) {
      final dismissed = storage
          .getString(StorageKeys.appUpdateDismissedVersion)
          .valueOrNull;
      if (dismissed == version) {
        return const AppUpdateCheckResult(status: AppUpdateStatus.upToDate);
      }
    }

    final rawHtmlUrl = (json['html_url'] as String?)?.trim();
    final releasePageUrl = (rawHtmlUrl != null && rawHtmlUrl.isNotEmpty)
        ? rawHtmlUrl
        : releasesPageUrl;
    final releaseNotes = (json['body'] as String? ?? '').trim();
    final assets = json['assets'] as List<dynamic>? ?? const [];

    final abis = await _getSupportedAbis();
    final selected = selectBestAsset(assets, abis, releasePageUrl);

    return AppUpdateCheckResult(
      status: AppUpdateStatus.updateAvailable,
      release: AppReleaseInfo(
        version: version,
        tagName: tagName,
        releaseNotes: releaseNotes,
        releasePageUrl: releasePageUrl,
        downloadUrl: selected.url,
        assetName: selected.assetName,
      ),
    );
  }

  /// Remembers [version] so automatic startup checks stay quiet until a newer
  /// release is published.
  Future<void> dismissVersion(String version) async {
    final storage = _storage;
    if (storage == null) return;
    await storage.setString(
      StorageKeys.appUpdateDismissedVersion,
      normalizeVersion(version),
    );
  }

  /// Opens [release]'s APK download URL in the browser, falling back to the
  /// GitHub Release page if needed.
  Future<bool> openDownload(AppReleaseInfo release) async {
    final opened = await _openUrl(release.downloadUrl);
    if (opened || release.downloadUrl == release.releasePageUrl) {
      return opened;
    }
    return _openUrl(release.releasePageUrl);
  }
}
