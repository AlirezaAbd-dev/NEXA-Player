import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_player/core/constants/storage_keys.dart';
import 'package:nexa_player/core/services/session/app_session_persistence_service.dart';
import 'package:nexa_player/core/services/session/app_session_snapshot.dart';
import 'package:nexa_player/core/utils/result.dart';
import 'package:nexa_player/features/library/domain/repositories/tracks_repository.dart';
import 'package:nexa_player/features/player/data/services/playback_queue_impl.dart';
import 'package:nexa_player/features/player/data/services/sleep_timer_service_impl.dart';
import 'package:nexa_player/features/player/domain/entities/playback_state.dart';
import 'package:nexa_player/features/player/domain/entities/queue_context.dart';
import 'package:nexa_player/features/player/domain/services/audio_engine.dart';
import 'package:nexa_player/features/player/presentation/providers/player_notifier.dart';
import 'package:nexa_player/shared/models/track.dart';
import 'package:nexa_player/shared/services/database/database_failure.dart';
import 'package:nexa_player/shared/services/storage/shared_preferences_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingAudioEngine implements IAudioEngine {
  final _statusCtrl = StreamController<PlaybackStatus>.broadcast();
  final _posCtrl = StreamController<Duration>.broadcast();
  final _durCtrl = StreamController<Duration>.broadcast();
  final _bufCtrl = StreamController<Duration>.broadcast();
  final _volCtrl = StreamController<double>.broadcast();
  final _spdCtrl = StreamController<double>.broadcast();

  PlaybackStatus _status = PlaybackStatus.idle;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _volume = 1.0;
  double _speed = 1.0;

  final List<({Track track, bool autoPlay})> loadCalls = [];
  final List<Duration> seekCalls = [];
  Completer<void>? holdNextLoad;
  int _loadGeneration = 0;

  @override
  Stream<PlaybackStatus> get statusStream => _statusCtrl.stream;
  @override
  Stream<Duration> get positionStream => _posCtrl.stream;
  @override
  Stream<Duration> get durationStream => _durCtrl.stream;
  @override
  Stream<Duration> get bufferedPositionStream => _bufCtrl.stream;
  @override
  Stream<double> get volumeStream => _volCtrl.stream;
  @override
  Stream<double> get speedStream => _spdCtrl.stream;

  @override
  PlaybackStatus get status => _status;
  @override
  Duration get position => _position;
  @override
  Duration get duration => _duration;
  @override
  double get volume => _volume;
  @override
  double get speed => _speed;

  void emitPosition(Duration pos) {
    _position = pos;
    _posCtrl.add(pos);
  }

  @override
  Future<void> load(Track track, {bool autoPlay = true}) async {
    final gen = ++_loadGeneration;
    loadCalls.add((track: track, autoPlay: autoPlay));
    if (holdNextLoad != null && !holdNextLoad!.isCompleted) {
      await holdNextLoad!.future;
    }
    if (gen != _loadGeneration) return;
    _duration = track.duration;
    _status = autoPlay ? PlaybackStatus.playing : PlaybackStatus.paused;
    _durCtrl.add(_duration);
    _statusCtrl.add(_status);
  }

  @override
  Future<void> play() async {
    _status = PlaybackStatus.playing;
    _statusCtrl.add(_status);
  }

  @override
  Future<void> pause() async {
    _status = PlaybackStatus.paused;
    _statusCtrl.add(_status);
  }

  @override
  Future<void> stop() async {
    _status = PlaybackStatus.idle;
    _position = Duration.zero;
    _statusCtrl.add(_status);
  }

  @override
  Future<void> seek(Duration position) async {
    seekCalls.add(position);
    _position = position;
    _posCtrl.add(position);
  }

  @override
  Future<void> setVolume(double volume) async {
    _volume = volume;
    _volCtrl.add(volume);
  }

  @override
  Future<void> setSpeed(double speed) async {
    _speed = speed;
    _spdCtrl.add(speed);
  }

  @override
  Future<void> setLoopMode(bool loop) async {}

  @override
  Future<void> dispose() async {
    await _statusCtrl.close();
    await _posCtrl.close();
    await _durCtrl.close();
    await _bufCtrl.close();
    await _volCtrl.close();
    await _spdCtrl.close();
  }
}

class _FakeTracksRepo implements ITracksRepository {
  _FakeTracksRepo(this._tracks);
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

void main() {
  const t1 = Track(
    id: 'trk-1',
    title: 'Starboy',
    artist: 'The Weeknd',
    duration: Duration(minutes: 3, seconds: 50),
    filePath: '/Music/starboy.mp3',
  );
  const t2 = Track(
    id: 'trk-2',
    title: 'Get Lucky',
    artist: 'Daft Punk',
    duration: Duration(minutes: 4, seconds: 8),
    filePath: '/Music/get_lucky.mp3',
  );

  group('PlayerNotifier & PlaybackQueue session restoration', () {
    late SharedPreferencesStorageService storage;
    late _RecordingAudioEngine engine;
    late PlaybackQueueImpl queue;
    late SleepTimerServiceImpl sleepTimer;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      storage = SharedPreferencesStorageService(prefs);
      engine = _RecordingAudioEngine();
      queue = PlaybackQueueImpl();
      sleepTimer = SleepTimerServiceImpl();
    });

    tearDown(() async {
      sleepTimer.dispose();
      queue.dispose();
      await engine.dispose();
    });

    test('restores queue, shuffled order, saved position, speed, and volume paused cleanly', () async {
      const sessionSnapshot = AppSessionSnapshot(
        playback: PlaybackSessionSnapshot(
          queueTrackIds: ['trk-2', 'trk-1'],
          originalTrackIds: ['trk-1', 'trk-2'],
          playNextTrackIds: ['trk-1'],
          currentIndex: 0,
          currentTrackId: 'trk-2',
          positionMs: 75000,
          speed: 1.25,
          volume: 0.7,
          wasPlaying: true,
          queueContextType: QueueCollectionType.folder,
          queueContextId: '/Music/Electronic',
          queueContextTitle: 'Electronic',
        ),
      );
      await storage.setString(
        StorageKeys.sessionSnapshotJson,
        sessionSnapshot.toJsonString(),
      );
      await storage.setString(
        StorageKeys.repeatMode,
        NexaRepeatMode.repeatList.storageValue,
      );
      await storage.setBool(StorageKeys.shuffleEnabled, true);

      final sessionService = AppSessionPersistenceService(
        storageService: storage,
        tracksRepository: _FakeTracksRepo({'trk-1': t1, 'trk-2': t2}),
      );
      await sessionService.preloadForStartup();

      final notifier = PlayerNotifier(
        engine: engine,
        queue: queue,
        sleepTimer: sleepTimer,
        storageService: storage,
        sessionService: sessionService,
      );

      // Let async load + seek settle
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(notifier.state.currentTrack?.id, 'trk-2');
      expect(notifier.state.status, PlaybackStatus.paused);
      expect(notifier.state.position, const Duration(seconds: 75));
      expect(notifier.state.speed, 1.25);
      expect(notifier.state.volume, 0.7);
      expect(notifier.state.repeatMode, NexaRepeatMode.repeatList);
      expect(notifier.state.isShuffled, isTrue);

      expect(queue.state.tracks.map((t) => t.id).toList(), ['trk-2', 'trk-1']);
      expect(queue.state.originalTracks.map((t) => t.id).toList(), ['trk-1', 'trk-2']);
      expect(queue.state.playNextIds, {'trk-1'});
      expect(queue.state.queueContext?.collectionId, '/Music/Electronic');

      // Engine must have loaded with autoPlay: false and seeked to 75s
      expect(engine.loadCalls.length, 1);
      expect(engine.loadCalls.first.track.id, 'trk-2');
      expect(engine.loadCalls.first.autoPlay, isFalse);
      expect(engine.seekCalls, [const Duration(seconds: 75)]);

      notifier.dispose();
    });

    test('aborts stale restoration if user starts playing a new track before restore completes', () async {
      const sessionSnapshot = AppSessionSnapshot(
        playback: PlaybackSessionSnapshot(
          queueTrackIds: ['trk-2'],
          originalTrackIds: ['trk-2'],
          currentIndex: 0,
          currentTrackId: 'trk-2',
          positionMs: 60000,
          wasPlaying: false,
        ),
      );
      await storage.setString(
        StorageKeys.sessionSnapshotJson,
        sessionSnapshot.toJsonString(),
      );

      final sessionService = AppSessionPersistenceService(
        storageService: storage,
        tracksRepository: _FakeTracksRepo({'trk-1': t1, 'trk-2': t2}),
      );
      await sessionService.preloadForStartup();

      final blocker = Completer<void>();
      engine.holdNextLoad = blocker;

      final notifier = PlayerNotifier(
        engine: engine,
        queue: queue,
        sleepTimer: sleepTimer,
        storageService: storage,
        sessionService: sessionService,
      );

      // Immediately play trk-1 while restore load of trk-2 is still awaiting
      engine.holdNextLoad = null;
      await notifier.playTrack(t1);
      blocker.complete();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(notifier.state.currentTrack?.id, 'trk-1');
      expect(notifier.state.isPlaying, isTrue);
      // Old 60s seek must never overwrite the newly chosen track!
      expect(engine.seekCalls, isEmpty);

      notifier.dispose();
    });

    test('persists playback mutations and live position through flushSession()', () async {
      final sessionService = AppSessionPersistenceService(
        storageService: storage,
        tracksRepository: _FakeTracksRepo({'trk-1': t1, 'trk-2': t2}),
      );
      await sessionService.preloadForStartup();

      final notifier = PlayerNotifier(
        engine: engine,
        queue: queue,
        sleepTimer: sleepTimer,
        storageService: storage,
        sessionService: sessionService,
      );

      await notifier.playQueue(
        const [t1, t2],
        initialIndex: 1,
        queueContext: const QueueContext.allSongs(),
      );
      await notifier.seek(const Duration(seconds: 42));
      await notifier.flushSession();

      final parsed = AppSessionSnapshot.tryParseJsonString(
        storage.getString(StorageKeys.sessionSnapshotJson).valueOrNull,
      );
      expect(parsed, isNotNull);
      expect(parsed!.playback.currentTrackId, 'trk-2');
      expect(parsed.playback.queueTrackIds, ['trk-1', 'trk-2']);
      expect(parsed.playback.positionMs, 42000);

      notifier.dispose();
    });
  });
}
