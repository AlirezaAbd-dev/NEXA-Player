import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_player/app/routes.dart';
import 'package:nexa_player/core/constants/storage_keys.dart';
import 'package:nexa_player/core/services/session/app_session_persistence_service.dart';
import 'package:nexa_player/core/services/session/app_session_snapshot.dart';
import 'package:nexa_player/core/utils/result.dart';
import 'package:nexa_player/features/library/domain/repositories/folders_repository.dart';
import 'package:nexa_player/features/library/domain/repositories/tracks_repository.dart';
import 'package:nexa_player/features/player/domain/entities/queue_context.dart';
import 'package:nexa_player/features/playlists/domain/models/smart_playlist.dart';
import 'package:nexa_player/shared/models/playlist.dart';
import 'package:nexa_player/shared/models/track.dart';
import 'package:nexa_player/shared/services/database/database_failure.dart';
import 'package:nexa_player/shared/services/storage/shared_preferences_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubTracksRepository implements ITracksRepository {
  _StubTracksRepository(this._tracks);
  final Map<String, Track> _tracks;

  @override
  Future<Result<Track?, DatabaseFailure>> getTrackById(String id) async =>
      Result.success(_tracks[id]);

  @override
  Future<Result<List<Track>, DatabaseFailure>> getAllTracks({
    TrackSortBy sortBy = TrackSortBy.title,
    bool ascending = true,
    String? searchQuery,
  }) async =>
      Result.success(_tracks.values.toList());

  @override
  Future<Result<void, DatabaseFailure>> deleteTrack(String trackId) async =>
      const Result.success(null);

  @override
  Future<Result<void, DatabaseFailure>> incrementPlayCount(String trackId) async =>
      const Result.success(null);

  @override
  Future<Result<void, DatabaseFailure>> insertTrack(Track track) async =>
      const Result.success(null);

  @override
  Future<Result<void, DatabaseFailure>> insertTracks(List<Track> tracks) async =>
      const Result.success(null);

  @override
  Future<Result<void, DatabaseFailure>> toggleFavorite(String trackId) async =>
      const Result.success(null);
}

class _StubFoldersRepository implements IFoldersRepository {
  _StubFoldersRepository(this.roots);
  final List<FolderNode> roots;

  @override
  Future<Result<List<FolderNode>, DatabaseFailure>> getFoldersTree(
    List<String> rootPaths,
  ) async =>
      Result.success(roots);
}

void main() {
  const t1 = Track(
    id: 't1',
    title: 'One',
    artist: 'Artist',
    duration: Duration(minutes: 3),
    filePath: '/Music/one.mp3',
  );
  const t2 = Track(
    id: 't2',
    title: 'Two',
    artist: 'Artist',
    duration: Duration(minutes: 4),
    filePath: '/Music/two.mp3',
  );
  const t3 = Track(
    id: 't3',
    title: 'Three',
    artist: 'Artist',
    duration: Duration(minutes: 2),
    filePath: '/Music/three.mp3',
  );

  group('AppSessionPersistenceService', () {
    late SharedPreferencesStorageService storage;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      storage = SharedPreferencesStorageService(prefs);
    });

    test('skips deleted tracks while keeping currentTrackId aligned and clamping position', () async {
      const seeded = AppSessionSnapshot(
        playback: PlaybackSessionSnapshot(
          queueTrackIds: ['t1', 't2', 't3'],
          originalTrackIds: ['t3', 't2', 't1'],
          playNextTrackIds: ['t1', 't3'],
          currentIndex: 2,
          currentTrackId: 't3',
          positionMs: 999999,
          speed: 1.5,
          volume: 0.65,
          wasPlaying: true,
          queueContextType: QueueCollectionType.folder,
          queueContextId: '/Music',
          queueContextTitle: 'Music',
        ),
        navigation: NavigationSessionSnapshot(
          activeShellRoute: AppRoutes.folders,
        ),
      );
      await storage.setString(
        StorageKeys.sessionSnapshotJson,
        seeded.toJsonString(),
      );

      // Simulate 't1' deleted from library
      final service = AppSessionPersistenceService(
        storageService: storage,
        tracksRepository: _StubTracksRepository({'t2': t2, 't3': t3}),
      );
      await service.preloadForStartup();

      final restored = service.consumeRestoredPlayback();
      expect(restored, isNotNull);
      expect(restored!.tracks.map((t) => t.id).toList(), ['t2', 't3']);
      expect(restored.originalTracks.map((t) => t.id).toList(), ['t3', 't2']);
      // t3 shifted from index 2 -> 1 cleanly!
      expect(restored.currentIndex, 1);
      expect(restored.currentTrack?.id, 't3');
      expect(restored.playNextIds, {'t3'});
      // Clamped to t3 duration (2 minutes = 120000ms)
      expect(restored.position, const Duration(minutes: 2));
      expect(restored.speed, 1.5);
      expect(restored.volume, 0.65);
      expect(restored.wasPlaying, isTrue);
      expect(restored.queueContext, const QueueContext.folder('/Music', title: 'Music'));
    });

    test('trims deleted leaf folders to nearest still-existing ancestor', () async {
      final roots = [
        const FolderNode(
          path: '/Music',
          name: 'Music',
          subFolders: [
            FolderNode(path: '/Music/Rock', name: 'Rock'),
          ],
        ),
      ];
      const seeded = AppSessionSnapshot(
        navigation: NavigationSessionSnapshot(
          activeShellRoute: AppRoutes.folders,
          folderNavigationStack: [
            '/Music',
            '/Music/Rock',
            '/Music/Rock/DeletedSubfolder',
          ],
        ),
      );
      await storage.setString(
        StorageKeys.sessionSnapshotJson,
        seeded.toJsonString(),
      );

      final service = AppSessionPersistenceService(
        storageService: storage,
        foldersRepository: _StubFoldersRepository(roots),
      );
      await service.preloadForStartup();

      expect(service.initialShellLocation, AppRoutes.folders);
      expect(service.restoredFolderStack, ['/Music', '/Music/Rock']);
    });

    test('reconstructs smart playlist detail entity on startup', () async {
      const seeded = AppSessionSnapshot(
        navigation: NavigationSessionSnapshot(
          activeShellRoute: AppRoutes.playlists,
          pushedRoute: AppRoutes.playlistDetail,
          pushedEntityId: 'smart_favorites',
        ),
      );
      await storage.setString(
        StorageKeys.sessionSnapshotJson,
        seeded.toJsonString(),
      );

      final service = AppSessionPersistenceService(storageService: storage);
      await service.preloadForStartup();

      final pending = service.consumePendingPushedRoute();
      expect(pending, isNotNull);
      expect(pending!.route, AppRoutes.playlistDetail);
      expect(pending.extra, isA<Playlist>());
      final playlist = pending.extra! as Playlist;
      expect(playlist.id, 'smart_favorites');
      expect(playlist.isSmart, isTrue);
      expect(playlist.smartCriteria, SmartPlaylistType.favorites.name);
      // One-shot consumption
      expect(service.consumePendingPushedRoute(), isNull);
    });

    test('flushNow persists debounced state immediately for process death safety', () async {
      final service = AppSessionPersistenceService(
        storageService: storage,
        writeDebounceInterval: const Duration(seconds: 10),
      );

      service.savePlaybackState(
        queueTracks: const [t1, t2],
        originalTracks: const [t1, t2],
        playNextIds: const {'t2'},
        currentIndex: 0,
        currentTrack: t1,
        queueContext: const QueueContext.allSongs(),
        positionMs: 44100,
        speed: 1.1,
        volume: 0.9,
        isPlaying: true,
        immediate: false,
      );
      service.saveSongsSearchQuery('midnight');
      await service.flushNow();

      final rehydrated = AppSessionSnapshot.tryParseJsonString(
        storage.getString(StorageKeys.sessionSnapshotJson).valueOrNull,
      );
      expect(rehydrated, isNotNull);
      expect(rehydrated!.playback.currentTrackId, 't1');
      expect(rehydrated.playback.positionMs, 44100);
      expect(rehydrated.libraryUi.songsSearchQuery, 'midnight');
    });
  });
}
