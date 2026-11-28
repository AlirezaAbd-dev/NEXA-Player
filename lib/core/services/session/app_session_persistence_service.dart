import 'dart:async';
import 'package:nexa_player/app/routes.dart';
import 'package:nexa_player/core/constants/storage_keys.dart';
import 'package:nexa_player/features/library/domain/repositories/albums_repository.dart';
import 'package:nexa_player/features/library/domain/repositories/artists_repository.dart';
import 'package:nexa_player/features/library/domain/repositories/folders_repository.dart';
import 'package:nexa_player/features/library/domain/repositories/tracks_repository.dart';
import 'package:nexa_player/features/player/domain/entities/queue_context.dart';
import 'package:nexa_player/features/playlists/domain/models/smart_playlist.dart';
import 'package:nexa_player/features/playlists/domain/repositories/playlists_repository.dart';
import 'package:nexa_player/shared/models/playlist.dart';
import 'package:nexa_player/shared/models/track.dart';
import 'package:nexa_player/shared/services/storage/storage_service.dart';
import 'app_session_snapshot.dart';

/// Hydrated playback payload ready for immediate restoration into `IPlaybackQueue`
/// and `PlayerNotifier` during cold startup.
class RestoredPlaybackSession {
  const RestoredPlaybackSession({
    required this.tracks,
    required this.originalTracks,
    required this.playNextIds,
    required this.currentIndex,
    required this.queueContext,
    required this.position,
    required this.speed,
    required this.volume,
    required this.wasPlaying,
    this.autoResumeOnStartup = false,
  });

  final List<Track> tracks;
  final List<Track> originalTracks;
  final Set<String> playNextIds;
  final int currentIndex;
  final QueueContext? queueContext;
  final Duration position;
  final double speed;
  final double volume;
  final bool wasPlaying;
  final bool autoResumeOnStartup;

  Track? get currentTrack =>
      (currentIndex >= 0 && currentIndex < tracks.length)
          ? tracks[currentIndex]
          : null;
}

/// Manages full session persistence and cold-start hydration across playback,
/// navigation routes, folder hierarchy stack, and library tab UI preferences.
class AppSessionPersistenceService {
  AppSessionPersistenceService({
    required IStorageService storageService,
    ITracksRepository? tracksRepository,
    IAlbumsRepository? albumsRepository,
    IArtistsRepository? artistsRepository,
    IPlaylistsRepository? playlistsRepository,
    IFoldersRepository? foldersRepository,
    Duration positionThrottleInterval = const Duration(seconds: 2),
    Duration writeDebounceInterval = const Duration(milliseconds: 180),
    bool autoResumePlaybackOnRestore = false,
  })  : _storageService = storageService,
        _tracksRepository = tracksRepository,
        _albumsRepository = albumsRepository,
        _artistsRepository = artistsRepository,
        _playlistsRepository = playlistsRepository,
        _foldersRepository = foldersRepository,
        _positionThrottleInterval = positionThrottleInterval,
        _writeDebounceInterval = writeDebounceInterval,
        _autoResumePlaybackOnRestore = autoResumePlaybackOnRestore;

  static const Set<String> _validShellRoutes = {
    AppRoutes.songs,
    AppRoutes.albums,
    AppRoutes.artists,
    AppRoutes.folders,
    AppRoutes.playlists,
    AppRoutes.search,
    AppRoutes.settings,
  };

  static const Set<String> _restorableOverlayRoutes = {
    AppRoutes.player,
    AppRoutes.equalizer,
    AppRoutes.lyrics,
    AppRoutes.albumDetail,
    AppRoutes.artistDetail,
    AppRoutes.playlistDetail,
  };

  final IStorageService _storageService;
  final ITracksRepository? _tracksRepository;
  final IAlbumsRepository? _albumsRepository;
  final IArtistsRepository? _artistsRepository;
  final IPlaylistsRepository? _playlistsRepository;
  final IFoldersRepository? _foldersRepository;
  final Duration _positionThrottleInterval;
  final Duration _writeDebounceInterval;
  final bool _autoResumePlaybackOnRestore;

  AppSessionSnapshot _snapshot = const AppSessionSnapshot();
  RestoredPlaybackSession? _restoredPlayback;
  Object? _restoredDetailEntity;
  String? _pendingPushedRoute;
  bool _pendingPushedRouteConsumed = false;
  bool _playbackRestoreConsumed = false;

  Timer? _debounceTimer;
  DateTime _lastPositionWriteAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastScrollWriteAt = DateTime.fromMillisecondsSinceEpoch(0);

  AppSessionSnapshot get snapshot => _snapshot;

  RestoredPlaybackSession? get restoredPlayback => _restoredPlayback;

  Object? get restoredDetailEntity => _restoredDetailEntity;

  String get initialShellLocation {
    final saved = _snapshot.navigation.activeShellRoute;
    return _validShellRoutes.contains(saved) ? saved : AppRoutes.songs;
  }

  List<String> get restoredFolderStack =>
      List<String>.unmodifiable(_snapshot.navigation.folderNavigationStack);

  LibraryUiStateSnapshot get restoredLibraryUi => _snapshot.libraryUi;

  /// Consumes restored playback session once during `PlayerNotifier` initialization.
  RestoredPlaybackSession? consumeRestoredPlayback() {
    if (_playbackRestoreConsumed) return null;
    _playbackRestoreConsumed = true;
    return _restoredPlayback;
  }

  /// Returns and marks the one-shot overlay route (`pushedRoute`) to re-open
  /// above the restored shell tab on the first frame.
  ({String route, Object? extra})? consumePendingPushedRoute() {
    if (_pendingPushedRouteConsumed) return null;
    _pendingPushedRouteConsumed = true;
    final route = _pendingPushedRoute;
    if (route == null || !_restorableOverlayRoutes.contains(route)) {
      return null;
    }
    if ((route == AppRoutes.albumDetail ||
            route == AppRoutes.artistDetail ||
            route == AppRoutes.playlistDetail) &&
        _restoredDetailEntity == null) {
      return null;
    }
    return (route: route, extra: _restoredDetailEntity);
  }

  /// Hydrates saved session snapshot and resolves database entities prior to `runApp()`.
  Future<void> preloadForStartup() async {
    _playbackRestoreConsumed = false;
    _pendingPushedRouteConsumed = false;
    _restoredPlayback = null;
    _restoredDetailEntity = null;
    _pendingPushedRoute = null;

    final raw =
        _storageService.getString(StorageKeys.sessionSnapshotJson).valueOrNull;
    final parsed = AppSessionSnapshot.tryParseJsonString(raw);
    if (parsed == null) {
      final fallbackRoute =
          _storageService.getString(StorageKeys.sessionLastRoute).valueOrNull;
      if (fallbackRoute != null && _validShellRoutes.contains(fallbackRoute)) {
        _snapshot = _snapshot.copyWith(
          navigation:
              _snapshot.navigation.copyWith(activeShellRoute: fallbackRoute),
        );
      }
      return;
    }

    _snapshot = parsed;
    await _resolveNavigationState();
    await _resolvePlaybackState();
  }

  Future<void> _resolveNavigationState() async {
    var nav = _snapshot.navigation;
    if (!_validShellRoutes.contains(nav.activeShellRoute)) {
      nav = nav.copyWith(activeShellRoute: AppRoutes.songs);
    }

    // Validate persisted folder stack if hierarchy is already populated.
    if (nav.folderNavigationStack.isNotEmpty && _foldersRepository != null) {
      final rootsResult = await _foldersRepository.getFoldersTree(const []);
      final roots = rootsResult.valueOrNull;
      if (roots != null && roots.isNotEmpty) {
        final validPrefix = <String>[];
        for (final path in nav.folderNavigationStack) {
          final exists = roots.any((root) => root.findByPath(path) != null);
          if (!exists) break;
          validPrefix.add(path);
        }
        if (validPrefix.length != nav.folderNavigationStack.length) {
          nav = nav.copyWith(folderNavigationStack: validPrefix);
        }
      }
    }

    // Resolve optional detail entity if user closed on album/artist/playlist detail.
    final pushed = nav.pushedRoute;
    final entityId = nav.pushedEntityId;
    if (pushed != null && _restorableOverlayRoutes.contains(pushed)) {
      if (pushed == AppRoutes.albumDetail &&
          entityId != null &&
          _albumsRepository != null) {
        _restoredDetailEntity =
            (await _albumsRepository.getAlbumById(entityId)).valueOrNull;
      } else if (pushed == AppRoutes.artistDetail &&
          entityId != null &&
          _artistsRepository != null) {
        _restoredDetailEntity =
            (await _artistsRepository.getArtistById(entityId)).valueOrNull;
      } else if (pushed == AppRoutes.playlistDetail && entityId != null) {
        _restoredDetailEntity = await _resolvePlaylistEntity(entityId);
      }

      if (pushed == AppRoutes.player ||
          pushed == AppRoutes.equalizer ||
          pushed == AppRoutes.lyrics ||
          _restoredDetailEntity != null) {
        _pendingPushedRoute = pushed;
      } else {
        nav = nav.copyWith(clearPushedRoute: true, clearPushedEntityId: true);
      }
    } else if (pushed != null) {
      nav = nav.copyWith(clearPushedRoute: true, clearPushedEntityId: true);
    }

    _snapshot = _snapshot.copyWith(navigation: nav);
  }

  Future<Playlist?> _resolvePlaylistEntity(String id) async {
    if (id.startsWith('smart_')) {
      final typeName = id.substring('smart_'.length);
      for (final type in SmartPlaylistType.values) {
        if (type.name == typeName) {
          final now = DateTime.now();
          return Playlist(
            id: id,
            name: type.title,
            isSmart: true,
            smartCriteria: type.name,
            createdAt: now,
            updatedAt: now,
            trackCount: 0,
          );
        }
      }
      return null;
    }
    if (_playlistsRepository == null) return null;
    return (await _playlistsRepository.getPlaylistById(id)).valueOrNull;
  }

  Future<void> _resolvePlaybackState() async {
    final pb = _snapshot.playback;
    if (!pb.hasSession) return;

    final trackCache = <String, Track?>{};
    Future<Track?> loadTrack(String id) async {
      if (trackCache.containsKey(id)) return trackCache[id];
      final resolved = _tracksRepository != null
          ? (await _tracksRepository.getTrackById(id)).valueOrNull
          : null;
      trackCache[id] = resolved;
      return resolved;
    }

    final resolvedQueue = <Track>[];
    for (final id in pb.queueTrackIds) {
      final track = await loadTrack(id);
      if (track != null) resolvedQueue.add(track);
    }

    final resolvedOriginal = <Track>[];
    for (final id in pb.originalTrackIds) {
      final track = await loadTrack(id);
      if (track != null) resolvedOriginal.add(track);
    }

    // Fallback when queue was empty or transient stream/file wasn't indexed in DB.
    final fallbackTrack = pb.tryParseFallbackTrack();
    if (resolvedQueue.isEmpty && fallbackTrack != null) {
      final isNetwork = fallbackTrack.filePath?.startsWith('http') == true;
      if (_tracksRepository == null || isNetwork) {
        resolvedQueue.add(fallbackTrack);
      } else if (pb.currentTrackId != null) {
        final byId = await loadTrack(pb.currentTrackId!);
        if (byId != null) resolvedQueue.add(byId);
      }
    }

    if (resolvedQueue.isEmpty) return;

    final effectiveOriginal = resolvedOriginal.isNotEmpty
        ? resolvedOriginal
        : List<Track>.from(resolvedQueue);

    int resolvedIndex = -1;
    if (pb.currentTrackId != null) {
      resolvedIndex =
          resolvedQueue.indexWhere((t) => t.id == pb.currentTrackId);
    }
    if (resolvedIndex < 0) {
      resolvedIndex =
          (pb.currentIndex >= 0 ? pb.currentIndex : 0)
              .clamp(0, resolvedQueue.length - 1);
    }

    final presentIds = resolvedQueue.map((t) => t.id).toSet();
    final playNextIds =
        pb.playNextTrackIds.where(presentIds.contains).toSet();

    final activeTrack = resolvedQueue[resolvedIndex];
    final maxMs = activeTrack.duration.inMilliseconds;
    final clampedPosMs =
        maxMs > 0 ? pb.positionMs.clamp(0, maxMs) : pb.positionMs;

    _restoredPlayback = RestoredPlaybackSession(
      tracks: resolvedQueue,
      originalTracks: effectiveOriginal,
      playNextIds: playNextIds,
      currentIndex: resolvedIndex,
      queueContext: pb.toQueueContext(),
      position: Duration(milliseconds: clampedPosMs),
      speed: pb.speed,
      volume: pb.volume,
      wasPlaying: pb.wasPlaying,
      autoResumeOnStartup: _autoResumePlaybackOnRestore,
    );
  }

  /// Updates complete playback queue and metadata snapshot.
  void savePlaybackState({
    required List<Track> queueTracks,
    required List<Track> originalTracks,
    required Set<String> playNextIds,
    required int currentIndex,
    required Track? currentTrack,
    required QueueContext? queueContext,
    required int positionMs,
    required double speed,
    required double volume,
    required bool isPlaying,
    bool immediate = false,
  }) {
    final nextPlayback = PlaybackSessionSnapshot(
      queueTrackIds: queueTracks.map((t) => t.id).toList(growable: false),
      originalTrackIds:
          originalTracks.map((t) => t.id).toList(growable: false),
      playNextTrackIds: playNextIds.toList(growable: false),
      currentIndex: currentIndex,
      currentTrackId: currentTrack?.id,
      fallbackCurrentTrackMap: currentTrack?.toMap(),
      positionMs: positionMs.clamp(0, 1 << 30),
      speed: speed.clamp(0.25, 3.0),
      volume: volume.clamp(0.0, 1.0),
      wasPlaying: isPlaying,
      queueContextType: queueContext?.collectionType,
      queueContextId: queueContext?.collectionId,
      queueContextTitle: queueContext?.collectionTitle,
    );

    _snapshot = _snapshot.copyWith(
      playback: nextPlayback,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _scheduleWrite(immediate: immediate);
  }

  /// Updates only elapsed playback position, throttled to prevent excessive writes.
  void updatePlaybackPosition(int positionMs) {
    final clamped = positionMs.clamp(0, 1 << 30);
    if (_snapshot.playback.positionMs == clamped) return;

    _snapshot = _snapshot.copyWith(
      playback: _snapshot.playback.copyWith(positionMs: clamped),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    final now = DateTime.now();
    if (now.difference(_lastPositionWriteAt) >= _positionThrottleInterval) {
      _lastPositionWriteAt = now;
      _scheduleWrite(immediate: true);
    }
  }

  /// Updates playback speed and volume cleanly in the snapshot.
  void updatePlaybackControls({double? speed, double? volume, bool? isPlaying}) {
    _snapshot = _snapshot.copyWith(
      playback: _snapshot.playback.copyWith(
        speed: speed?.clamp(0.25, 3.0),
        volume: volume?.clamp(0.0, 1.0),
        wasPlaying: isPlaying,
      ),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _scheduleWrite(immediate: false);
  }

  /// Updates active shell route (`/songs`, `/folders`, etc.) immediately.
  void saveActiveShellRoute(String route) {
    if (!_validShellRoutes.contains(route)) return;
    if (_snapshot.navigation.activeShellRoute == route &&
        _snapshot.navigation.pushedRoute == null) {
      return;
    }
    _snapshot = _snapshot.copyWith(
      navigation: _snapshot.navigation.copyWith(
        activeShellRoute: route,
        clearPushedRoute: true,
        clearPushedEntityId: true,
      ),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _scheduleWrite(immediate: true);
  }

  /// Tracks currently pushed root overlay (`/player`, `/album-detail`, etc.).
  void savePushedRoute(String? route, {String? entityId}) {
    final normalized =
        (route != null && _restorableOverlayRoutes.contains(route))
            ? route
            : null;
    if (_snapshot.navigation.pushedRoute == normalized &&
        _snapshot.navigation.pushedEntityId == entityId) {
      return;
    }
    _snapshot = _snapshot.copyWith(
      navigation: _snapshot.navigation.copyWith(
        pushedRoute: normalized,
        clearPushedRoute: normalized == null,
        pushedEntityId: normalized != null ? entityId : null,
        clearPushedEntityId: normalized == null || entityId == null,
      ),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _scheduleWrite(immediate: true);
  }

  /// Clears pushed overlay metadata when popped back to the underlying shell tab.
  void clearPushedRoute() {
    if (_snapshot.navigation.pushedRoute == null) return;
    _snapshot = _snapshot.copyWith(
      navigation: _snapshot.navigation.copyWith(
        clearPushedRoute: true,
        clearPushedEntityId: true,
      ),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _scheduleWrite(immediate: true);
  }

  /// Persists the exact folder navigation stack immediately.
  void saveFolderNavigationStack(List<String> stack) {
    final normalized = List<String>.unmodifiable(stack);
    _snapshot = _snapshot.copyWith(
      navigation: _snapshot.navigation.copyWith(
        folderNavigationStack: normalized,
      ),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _scheduleWrite(immediate: true);
  }

  /// Persists sort preferences for a library tab (`songs`, `albums`, `artists`, `folders`, `playlists`).
  void saveTabSort(String tabKey, {required String sortBy, required bool ascending}) {
    final nextSortBy = Map<String, String>.from(_snapshot.libraryUi.tabSortBy)
      ..[tabKey] = sortBy;
    final nextAsc = Map<String, bool>.from(_snapshot.libraryUi.tabSortAscending)
      ..[tabKey] = ascending;

    _snapshot = _snapshot.copyWith(
      libraryUi: _snapshot.libraryUi.copyWith(
        tabSortBy: nextSortBy,
        tabSortAscending: nextAsc,
      ),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _scheduleWrite(immediate: true);
  }

  /// Persists search query on the Songs tab.
  void saveSongsSearchQuery(String query) {
    if (_snapshot.libraryUi.songsSearchQuery == query) return;
    _snapshot = _snapshot.copyWith(
      libraryUi: _snapshot.libraryUi.copyWith(songsSearchQuery: query),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _scheduleWrite(immediate: false);
  }

  /// Updates scroll offset for [scrollKey], debounced/throttled cleanly.
  void updateTabScrollOffset(String scrollKey, double offset) {
    if (!offset.isFinite || offset < 0) return;
    final nextOffsets =
        Map<String, double>.from(_snapshot.libraryUi.tabScrollOffsets)
          ..[scrollKey] = offset;
    _snapshot = _snapshot.copyWith(
      libraryUi: _snapshot.libraryUi.copyWith(tabScrollOffsets: nextOffsets),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    final now = DateTime.now();
    if (now.difference(_lastScrollWriteAt) >= const Duration(milliseconds: 500)) {
      _lastScrollWriteAt = now;
      _scheduleWrite(immediate: false);
    }
  }

  /// Flushes the latest in-memory session snapshot immediately to disk.
  Future<void> flushNow() async {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    await _writeToStorage();
  }

  void _scheduleWrite({required bool immediate}) {
    _debounceTimer?.cancel();
    if (immediate) {
      unawaited(_writeToStorage());
      return;
    }
    _debounceTimer = Timer(_writeDebounceInterval, () {
      _debounceTimer = null;
      unawaited(_writeToStorage());
    });
  }

  Future<void> _writeToStorage() async {
    await _storageService.setString(
      StorageKeys.sessionSnapshotJson,
      _snapshot.toJsonString(),
    );
    await _storageService.setString(
      StorageKeys.sessionLastRoute,
      _snapshot.navigation.activeShellRoute,
    );
    final trackId = _snapshot.playback.currentTrackId;
    if (trackId != null) {
      await _storageService.setString(StorageKeys.lastTrackId, trackId);
    }
    await _storageService.setString(
      StorageKeys.lastPositionMs,
      _snapshot.playback.positionMs.toString(),
    );
  }

  /// Releases pending debounce timers without clearing saved disk state.
  void dispose() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
  }
}
