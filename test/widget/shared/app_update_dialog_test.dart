import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_player/core/services/update/app_update_service.dart';
import 'package:nexa_player/shared/widgets/feedback/app_update_dialog.dart';

void main() {
  const sampleRelease = AppReleaseInfo(
    version: '1.6.0',
    tagName: 'v1.6.0',
    releaseNotes: '• Added update notifications\n• Improved stability',
    releasePageUrl: 'https://github.com/AlirezaAbd-dev/NEXA-Player/releases/tag/v1.6.0',
    downloadUrl: 'https://github.com/AlirezaAbd-dev/NEXA-Player/releases/download/v1.6.0/app-arm64-v8a-release.apk',
    assetName: 'app-arm64-v8a-release.apk',
  );

  testWidgets('AppUpdateDialog renders version info, notes, and triggers callbacks',
      (tester) async {
    var downloadTapped = false;
    var skipTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              key: const ValueKey('open_update_dialog'),
              onPressed: () {
                AppUpdateDialog.show(
                  context,
                  release: sampleRelease,
                  currentVersion: '1.5.2',
                  onDownload: () => downloadTapped = true,
                  onSkipVersion: () => skipTapped = true,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('open_update_dialog')));
    await tester.pumpAndSettle();

    expect(find.text('Update Available'), findsOneWidget);
    expect(find.text('v1.5.2 → v1.6.0'), findsOneWidget);
    expect(find.textContaining('Added update notifications'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('update_download_btn')));
    await tester.pumpAndSettle();
    expect(downloadTapped, isTrue);

    await tester.tap(find.byKey(const ValueKey('open_update_dialog')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('update_skip_btn')));
    await tester.pumpAndSettle();
    expect(skipTapped, isTrue);
  });
}
