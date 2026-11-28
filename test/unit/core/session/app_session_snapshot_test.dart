import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_player/app/routes.dart';
import 'package:nexa_player/core/services/session/app_session_snapshot.dart';
import 'package:nexa_player/features/player/domain/entities/queue_context.dart';
import 'package:nexa_player/shared/models/track.dart';

void main() {
  group('AppSessionSnapshot serialization', () {
    test('round-trips full playback, navigation, folder stack, and library UI state', () {
      const fallbackTrack = Track(
        id: 'trk-2',
        title: 'Get Lucky',
        artist: 'Daft Punk',
        album: 'Random Access Memories',
        duration: Duration(minutes: 4, seconds: 8),
        filePath: '/storage/emulated/0/Music/Electronic/Get Lucky.mp3',
      );

      final snapshot = AppSessionSnapshot(
        updatedAtMs: 1715000000123,
        playback: PlaybackSessionSnapshot(
          queueTrackIds: const ['trk-1', 'trk-2', 'trk-3'],
          originalTrackIds: const ['trk-3', 'trk-1', 'trk-2'],
          playNextTrackIds: const ['trk-3'],
          currentIndex: 1,
          currentTrackId: 'trk-2',
          fallbackCurrentTrackMap: fallbackTrack.toMap(),
          positionMs: 105400,
          speed: 1.25,
          volume: 0.8,
          wasPlaying: true,
          queueContextType: QueueCollectionType.folder,
          queueContextId: '/storage/emulated/0/Music/Electronic',
          queueContextTitle: 'Electronic',
        ),
        navigation: const NavigationSessionSnapshot(
          activeShellRoute: AppRoutes.folders,
          pushedRoute: AppRoutes.player,
          pushedEntityId: null,
          folderNavigationStack: [
            '/storage/emulated/0/Music',
            '/storage/emulated/0/Music/Electronic',
          ],
        ),
        libraryUi: const LibraryUiStateSnapshot(
          tabSortBy: {'songs': 'dateAdded', 'folders': 'name'},
          tabSortAscending: {'songs': false, 'folders': true},
          songsSearchQuery: 'daft',
          tabScrollOffsets: {
            'songs': 320.5,
            'folders:/storage/emulated/0/Music/Electronic': 140.0,
          },
        ),
      );

      final raw = snapshot.toJsonString();
      final decoded = AppSessionSnapshot.tryParseJsonString(raw);

      expect(decoded, isNotNull);
      expect(decoded!.version, AppSessionSnapshot.currentVersion);
      expect(decoded.playback.queueTrackIds, ['trk-1', 'trk-2', 'trk-3']);
      expect(decoded.playback.originalTrackIds, ['trk-3', 'trk-1', 'trk-2']);
      expect(decoded.playback.playNextTrackIds, ['trk-3']);
      expect(decoded.playback.currentIndex, 1);
      expect(decoded.playback.currentTrackId, 'trk-2');
      expect(decoded.playback.positionMs, 105400);
      expect(decoded.playback.speed, 1.25);
      expect(decoded.playback.volume, 0.8);
      expect(decoded.playback.wasPlaying, isTrue);
      expect(
        decoded.playback.toQueueContext(),
        const QueueContext.folder(
          '/storage/emulated/0/Music/Electronic',
          title: 'Electronic',
        ),
      );
      expect(decoded.playback.tryParseFallbackTrack()?.id, 'trk-2');
      expect(decoded.navigation.activeShellRoute, AppRoutes.folders);
      expect(decoded.navigation.pushedRoute, AppRoutes.player);
      expect(decoded.navigation.folderNavigationStack, [
        '/storage/emulated/0/Music',
        '/storage/emulated/0/Music/Electronic',
      ]);
      expect(decoded.libraryUi.tabSortBy['folders'], 'name');
      expect(decoded.libraryUi.tabSortAscending['songs'], isFalse);
      expect(decoded.libraryUi.songsSearchQuery, 'daft');
      expect(decoded.libraryUi.tabScrollOffsets['songs'], 320.5);
    });

    test('degrades safely on malformed or partial JSON and out-of-range numbers', () {
      expect(AppSessionSnapshot.tryParseJsonString(null), isNull);
      expect(AppSessionSnapshot.tryParseJsonString(''), isNull);
      expect(AppSessionSnapshot.tryParseJsonString('{broken json'), isNull);

      final clamped = AppSessionSnapshot.tryParseJsonString('''
      {
        "playback": {
          "positionMs": -50,
          "speed": 99.0,
          "volume": -2.0,
          "queueContextType": "nonexistent_enum"
        },
        "libraryUi": {
          "tabScrollOffsets": {"songs": -10, "albums": 42}
        }
      }
      ''');

      expect(clamped, isNotNull);
      expect(clamped!.playback.positionMs, 0);
      expect(clamped.playback.speed, 3.0);
      expect(clamped.playback.volume, 0.0);
      expect(clamped.playback.queueContextType, isNull);
      expect(clamped.libraryUi.tabScrollOffsets.containsKey('songs'), isFalse);
      expect(clamped.libraryUi.tabScrollOffsets['albums'], 42.0);
    });
  });
}
