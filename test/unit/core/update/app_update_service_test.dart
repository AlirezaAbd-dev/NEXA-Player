import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_player/core/constants/storage_keys.dart';
import 'package:nexa_player/core/services/update/app_update_service.dart';

import '../../../helpers/mock_services.dart';

void main() {
  group('AppUpdateService.normalizeVersion & isVersionNewer', () {
    test('normalizes prefixes, build numbers, and prerelease suffixes', () {
      expect(AppUpdateService.normalizeVersion('v1.5.3'), equals('1.5.3'));
      expect(AppUpdateService.normalizeVersion('V2.0.1+12'), equals('2.0.1'));
      expect(AppUpdateService.normalizeVersion(' 1.6.0-beta.1 '), equals('1.6.0'));
    });

    test('compares major, minor, and patch segments accurately', () {
      expect(AppUpdateService.isVersionNewer('v1.5.3', '1.5.2'), isTrue);
      expect(AppUpdateService.isVersionNewer('1.6.0', '1.5.9'), isTrue);
      expect(AppUpdateService.isVersionNewer('2.0.0+1', '1.9.9+99'), isTrue);
      expect(AppUpdateService.isVersionNewer('v1.5.2', '1.5.2'), isFalse);
      expect(AppUpdateService.isVersionNewer('1.5.2+20', '1.5.2'), isFalse);
      expect(AppUpdateService.isVersionNewer('1.4.9', '1.5.2'), isFalse);
    });
  });

  group('AppUpdateService.selectBestAsset', () {
    const fallbackUrl = 'https://github.com/AlirezaAbd-dev/NEXA-Player/releases/tag/v1.6.0';
    final assets = [
      {
        'name': 'app-arm64-v8a-release.apk',
        'browser_download_url': 'https://example.com/arm64.apk',
      },
      {
        'name': 'app-armeabi-v7a-release.apk',
        'browser_download_url': 'https://example.com/v7a.apk',
      },
      {
        'name': 'app-x86_64-release.apk',
        'browser_download_url': 'https://example.com/x86_64.apk',
      },
      {
        'name': 'app-release.apk',
        'browser_download_url': 'https://example.com/universal.apk',
      },
    ];

    test('matches device ABIs in priority order', () {
      expect(
        AppUpdateService.selectBestAsset(assets, ['arm64-v8a', 'armeabi-v7a'], fallbackUrl).url,
        equals('https://example.com/arm64.apk'),
      );
      expect(
        AppUpdateService.selectBestAsset(assets, ['armeabi-v7a'], fallbackUrl).url,
        equals('https://example.com/v7a.apk'),
      );
      expect(
        AppUpdateService.selectBestAsset(assets, ['x86_64'], fallbackUrl).url,
        equals('https://example.com/x86_64.apk'),
      );
    });

    test('falls back to universal APK, then any APK, then release HTML page', () {
      expect(
        AppUpdateService.selectBestAsset(assets, ['mips'], fallbackUrl).url,
        equals('https://example.com/universal.apk'),
      );
      final singleApk = [
        {
          'name': 'nexa-custom.apk',
          'browser_download_url': 'https://example.com/custom.apk',
        },
      ];
      expect(
        AppUpdateService.selectBestAsset(singleApk, ['arm64-v8a'], fallbackUrl).url,
        equals('https://example.com/custom.apk'),
      );
      expect(
        AppUpdateService.selectBestAsset(const [], ['arm64-v8a'], fallbackUrl).url,
        equals(fallbackUrl),
      );
    });
  });

  group('AppUpdateService.checkForUpdate', () {
    String releaseJson({
      String tagName = 'v1.6.0',
      bool draft = false,
      bool prerelease = false,
      String body = '- Bug fixes\n- Performance improvements',
    }) {
      return jsonEncode({
        'tag_name': tagName,
        'draft': draft,
        'prerelease': prerelease,
        'html_url': 'https://github.com/AlirezaAbd-dev/NEXA-Player/releases/tag/$tagName',
        'body': body,
        'assets': [
          {
            'name': 'app-arm64-v8a-release.apk',
            'browser_download_url': 'https://example.com/$tagName-arm64.apk',
          },
          {
            'name': 'app-release.apk',
            'browser_download_url': 'https://example.com/$tagName-universal.apk',
          },
        ],
      });
    }

    test('returns updateAvailable with matched ABI APK when newer release exists', () async {
      final storage = FakeStorageService();
      var now = DateTime(2026, 12, 25, 12, 0);
      final service = AppUpdateService(
        storage: storage,
        currentVersion: '1.5.2',
        clock: () => now,
        httpGet: (_) async => releaseJson(),
        getSupportedAbis: () async => ['arm64-v8a'],
      );

      final result = await service.checkForUpdate();
      expect(result.status, equals(AppUpdateStatus.updateAvailable));
      expect(result.release, isNotNull);
      expect(result.release!.version, equals('1.6.0'));
      expect(result.release!.downloadUrl, equals('https://example.com/v1.6.0-arm64.apk'));
      expect(
        storage.getString(StorageKeys.appUpdateLastCheckedMs).valueOrNull,
        equals(now.millisecondsSinceEpoch.toString()),
      );
    });

    test('throttles non-forced checks within checkInterval and allows force override', () async {
      final storage = FakeStorageService();
      var now = DateTime(2026, 12, 25, 12, 0);
      var callCount = 0;
      final service = AppUpdateService(
        storage: storage,
        currentVersion: '1.5.2',
        clock: () => now,
        httpGet: (_) async {
          callCount++;
          return releaseJson();
        },
      );

      await service.checkForUpdate();
      expect(callCount, equals(1));

      now = now.add(const Duration(hours: 2));
      final throttled = await service.checkForUpdate();
      expect(throttled.status, equals(AppUpdateStatus.upToDate));
      expect(callCount, equals(1));

      final forced = await service.checkForUpdate(force: true);
      expect(forced.status, equals(AppUpdateStatus.updateAvailable));
      expect(callCount, equals(2));
    });

    test('suppresses dismissed versions unless force is true', () async {
      final storage = FakeStorageService();
      final service = AppUpdateService(
        storage: storage,
        currentVersion: '1.5.2',
        httpGet: (_) async => releaseJson(tagName: 'v1.6.0'),
      );

      await service.dismissVersion('v1.6.0');
      final automatic = await service.checkForUpdate();
      expect(automatic.status, equals(AppUpdateStatus.upToDate));

      final forced = await service.checkForUpdate(force: true);
      expect(forced.status, equals(AppUpdateStatus.updateAvailable));
    });

    test('ignores drafts and prereleases', () async {
      final serviceDraft = AppUpdateService(
        currentVersion: '1.5.2',
        httpGet: (_) async => releaseJson(draft: true),
      );
      expect((await serviceDraft.checkForUpdate()).status, equals(AppUpdateStatus.upToDate));

      final servicePre = AppUpdateService(
        currentVersion: '1.5.2',
        httpGet: (_) async => releaseJson(prerelease: true),
      );
      expect((await servicePre.checkForUpdate()).status, equals(AppUpdateStatus.upToDate));
    });

    test('returns failed on network error or invalid JSON', () async {
      final failedNet = AppUpdateService(
        currentVersion: '1.5.2',
        httpGet: (_) async => null,
      );
      expect((await failedNet.checkForUpdate()).status, equals(AppUpdateStatus.failed));

      final failedJson = AppUpdateService(
        currentVersion: '1.5.2',
        httpGet: (_) async => '{not json',
      );
      expect((await failedJson.checkForUpdate()).status, equals(AppUpdateStatus.failed));
    });
  });
}
