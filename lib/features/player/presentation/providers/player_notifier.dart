import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../core/constants/storage_keys.dart';
import '../../../../core/services/audio/audio_telemetry_service.dart';
import '../../../../core/services/library/library_sync_bus.dart';
import '../../../../core/services/session/app_session_persistence_service.dart';
import '../../../../shared/models/track.dart';
import '../../../../shared/services/storage/storage_service.dart';
import '../../../library/domain/repositories/tracks_repository.dart';
import '../../data/services/nexa_audio_handler.dart';
import '../../domain/entities/playback_state.dart';
import '../../domain/entities/queue_context.dart';
import '../../domain/services/audio_engine.dart';
import '../../domain/services/playback_queue.dart';
import '../../domain/services/queue_list_navigator.dart';
import '../../domain/services/sleep_timer_service.dart';

/// State notifier managing playback lifecycle, queue interactions,
/// engine synchronization, Stellio 5-mode repeat, and state persistence.
class PlayerNotifier extends StateNotifier<PlaybackState> {
  PlayerNotifier({
    required IAudioEngine engine,
    required IPlaybackQueue queue,
    required ISleepTimerService sleepTimer,
    ITracksRepository? tracksRepository,
    IQueueListNavigator? listNavigator,
    IStorageService? storageService,
    IAudioTelemetryService? telemetryService,
    LibrarySyncBus? syncBus,
    NexaAudioHandler? audioHandler,
    AppSessionPersistenceService? sessionService,
  })  : _engine = engine,
        _queue = queue,
        _sleepTimer = sleepTimer,
        _tracksRepository = tracksRepository,
        _listNavigator = listNavigator,
        _storageService = storageService,
        _telemetryService = telemetryService,
        _syncBus = syncBus,
        _audioHandler = audioHandler,
        _sessionService = sessionService,
        super(_buildInitialState(queue, storageService)) {
    _syncInitialQueueModes();
    _bindStreams();
    _bindAudioHandler();
    unawaited(_restoreSavedSession());
  }

  static PlaybackState _buildInitialState(
    IPlaybackQueue queue,
    IStorageService? storageService,
  ) {
    final storedRepeat =
        storageService?.getString(StorageKeys.repeatMode).valueOrNull;
    final initialRepeat = storedRepeat != null
        ? NexaRepeatMode.fromStorage(storedRepeat)
        : queue.state.repeatMode;
    final storedShuffle =
        storageService?.getBool(StorageKeys.shuffleEnabled).valueOrNull ??
            queue.state.isShuffled;
    return PlaybackState(
      repeatMode: initialRepeat,
      isShuffled: storedShuffle,
      playbackMode:
          initialRepeat.toLegacyPlaybackMode(isShuffled: storedShuffle),
      queueVersion: queue.state.queueVersion,
    );
  }

  final IAudioEngine _engine;
  final IPlaybackQueue _queue;
  final ISleepTimerService _sleepTimer;
  final ITracksRepository? _tracksRepository;
  final IQueueListNavigator? _listNavigator;
  final IStorageService? _storageService;
  final IAudioTelemetryService? _telemetryService;
  final LibrarySyncBus? _syncBus;
  final NexaAudioHandler? _audioHandler;
  final AppSessionPersistenceService? _sessionService;
  final List<StreamSubscription> _subscriptions = [];
  int _loadEpoch = 0;
  int _recordedPlayEpoch = -1;
  bool _checkedNotificationPermission = false;
  bool _isRestoringPlayback = false;

  void _bindAudioHandler() {
    _audioHandler?.bindTransportCallbacks(
      onPlay: play,
      onPause: pause,
      onStop: stop,
      onSeek: seek,
      onSkipNext: skipNext,
      onSkipPrevious: skipPrevious,
      onToggleFavorite: toggleFavorite,
    );
  }

  void _requestAndroidNotificationPermissionOnce() {
    if (_checkedNotificationPermission) return;
    _checkedNotificationPermission = true;
    if (Platform.environment.containsKey('FLUTTER_TEST') || !Platform.isAndroid) {
      return;
    }
    unawaited(
      Permission.notification.status.then((status) async {
        if (status.isDenied) {
          await Permission.notification.request();
        }
      }).catchError((_) {}),
    );
  }

  void _syncInitialQueueModes() {
    if (_queue.state.repeatMode != state.repeatMode) {
      _queue.setRepeatMode(state.repeatMode);
    }
    if (_queue.state.isShuffled != state.isShuffled) {
      _queue.setShuffle(state.isShuffled);
    }
  }

  void _persistPlaybackSnapshot({bool immediate = true}) {
    if (_isRestoringPlayback) return;
    final service = _sessionService;
    if (service == null) return;
    final q = _queue.state;
    service.savePlaybackState(
      queueTracks: q.tracks,
      originalTracks: q.originalTracks,
      playNextIds: q.playNextIds,
      currentIndex: q.currentIndex,
      currentTrack: state.currentTrack ?? q.currentTrack,
      queueContext: q.queueContext,
      positionMs: state.position.inMilliseconds,
      speed: state.speed,
      volume: state.volume,
      isPlaying: state.isPlaying,
      immediate: immediate,
    );
  }

  /// Flushes complete playback session (track, queue, position, speed, volume) to disk.
  Future<void> flushSession() async {
    _persistPlaybackSnapshot(immediate: true);
    await _sessionService?.flushNow();
  }

  Future<void> _restoreSavedSession() async {
    final restored = _sessionService?.consumeRestoredPlayback();
    if (restored == null || restored.tracks.isEmpty) return;

    final track = restored.currentTrack ?? restored.tracks.first;
    final epoch = ++_loadEpoch;
    _isRestoringPlayback = true;
    try {
      _queue.restoreState(PlaybackQueueState(
        tracks: restored.tracks,
        originalTracks: restored.originalTracks,
        currentIndex: restored.currentIndex,
        repeatMode: state.repeatMode,
        isShuffled: state.isShuffled,
        queueContext: restored.queueContext,
        playNextIds: restored.playNextIds,
      ));

      state = state.copyWith(
        currentTrack: track,
        status: PlaybackStatus.paused,
        position: restored.position,
        duration: track.duration,
        volume: restored.volume,
        speed: restored.speed,
        queueVersion: _queue.state.queueVersion,
      );
      _audioHandler?.updateMediaTrack(track);

      await _engine.load(track, autoPlay: false);
      if (!mounted || epoch != _loadEpoch) return;

      if ((restored.volume - 1.0).abs() > 0.001) {
        await _engine.setVolume(restored.volume);
        if (!mounted || epoch != _loadEpoch) return;
      }
      if ((restored.speed - 1.0).abs() > 0.001) {
        await _engine.setSpeed(restored.speed);
        if (!mounted || epoch != _loadEpoch) return;
      }
      if (restored.position > Duration.zero) {
        await _engine.seek(restored.position);
        if (!mounted || epoch != _loadEpoch) return;
      }

      final restoredDuration =
          _engine.duration > Duration.zero ? _engine.duration : track.duration;
      state = state.copyWith(
        status: PlaybackStatus.paused,
        position: restored.position,
        duration: restoredDuration,
        volume: restored.volume,
        speed: restored.speed,
        queueVersion: _queue.state.queueVersion,
      );

      if (restored.autoResumeOnStartup && restored.wasPlaying) {
        _isRestoringPlayback = false;
        await play();
      }
    } catch (_) {
      // If restored audio file fails to load, keep UI safely paused without crashing boot.
    } finally {
      if (epoch == _loadEpoch) {
        _isRestoringPlayback = false;
      }
    }
  }

  void _bindStreams() {
    _subscriptions.add(
      _engine.statusStream.listen((status) {
        if (_isRestoringPlayback) return;
        state = state.copyWith(status: status);
        if (status == PlaybackStatus.playing || status == PlaybackStatus.paused) {
          _persistPlaybackSnapshot(immediate: true);
        }
        if (status == PlaybackStatus.completed) {
          _maybeRecordPlayCount(forceOnCompletion: true);
          skipNext();
        }
      }),
    );

    _subscriptions.add(
      _engine.positionStream.listen((pos) {
        if (_isRestoringPlayback) return;
        state = state.copyWith(position: pos);
        _sessionService?.updatePlaybackPosition(pos.inMilliseconds);
        _maybeRecordPlayCount();
      }),
    );

    _subscriptions.add(
      _engine.durationStream.listen((dur) {
        if (_isRestoringPlayback) return;
        state = state.copyWith(duration: dur);
      }),
    );

    _subscriptions.add(
      _engine.bufferedPositionStream.listen((buf) {
        state = state.copyWith(bufferedPosition: buf);
      }),
    );

    _subscriptions.add(
      _engine.volumeStream.listen((vol) {
        if (_isRestoringPlayback) return;
        state = state.copyWith(volume: vol);
        _sessionService?.updatePlaybackControls(volume: vol);
      }),
    );

    _subscriptions.add(
      _engine.speedStream.listen((spd) {
        if (_isRestoringPlayback) return;
        state = state.copyWith(speed: spd);
        _sessionService?.updatePlaybackControls(speed: spd);
      }),
    );

    _subscriptions.add(
      _queue.queueStream.listen((qState) {
        state = state.copyWith(
          currentTrack: qState.currentTrack,
          playbackMode: qState.mode,
          repeatMode: qState.repeatMode,
          isShuffled: qState.isShuffled,
          queueVersion: qState.queueVersion,
          clearCurrentTrack: qState.currentTrack == null,
        );
        if (!_isRestoringPlayback) {
          _persistPlaybackSnapshot(immediate: true);
        }
      }),
    );
  }

  /// Atomically replaces the active queue with [tracks], purging any previous
  /// `playNext` entries, and begins playing [tracks[initialIndex]].
  Future<void> playQueue(
    List<Track> tracks, {
    int initialIndex = 0,
    PlaybackMode? mode,
    NexaRepeatMode? repeatMode,
    QueueContext? queueContext,
  }) async {
    if (tracks.isEmpty) return;
    final clampedIndex = initialIndex.clamp(0, tracks.length - 1);
    _queue.setQueue(
      tracks,
      initialIndex: clampedIndex,
      mode: mode,
      repeatMode: repeatMode,
      queueContext: queueContext,
    );
    final activeTrack = _queue.state.currentTrack ?? tracks[clampedIndex];
    await _loadAndPlay(activeTrack);
  }

  /// Plays [track]. If [queue] is provided, atomically replaces the active queue
  /// with [initialIndex]. If [queue] is omitted and [track] is not already the
  /// active track in queue, atomically replaces the queue with `[track]` so
  /// stale `playNext` entries never desync UI/Next from the active audio.
  Future<void> playTrack(
    Track track, {
    List<Track>? queue,
    int? initialIndex,
    QueueContext? queueContext,
  }) async {
    if (queue != null && queue.isNotEmpty) {
      final index = initialIndex ?? queue.indexWhere((t) => t.id == track.id);
      final resolvedIndex = index >= 0 ? index.clamp(0, queue.length - 1) : 0;
      _queue.setQueue(
        queue,
        initialIndex: resolvedIndex,
        queueContext: queueContext,
      );
    } else if (_queue.state.isEmpty || _queue.state.currentTrack?.id != track.id) {
      _queue.setQueue([track], initialIndex: 0, queueContext: queueContext);
    }

    final activeTrack = _queue.state.currentTrack ?? track;
    await _loadAndPlay(activeTrack);
  }

  Future<void> _loadAndPlay(Track track) async {
    _requestAndroidNotificationPermissionOnce();
    _isRestoringPlayback = false;
    final epoch = ++_loadEpoch;
    state = state.copyWith(
      currentTrack: track,
      position: Duration.zero,
      queueVersion: _queue.state.queueVersion,
      status: PlaybackStatus.loading,
    );
    _audioHandler?.updateMediaTrack(track);
    _persistPlaybackSnapshot(immediate: true);

    if (_telemetryService != null &&
        ((track.bitrate ?? 0) <= 0 ||
            track.codec == null ||
            track.sampleRate == null)) {
      unawaited(
        _telemetryService.hydrateTrackTelemetry(track).then((enriched) {
          if (mounted &&
              epoch == _loadEpoch &&
              enriched != track &&
              state.currentTrack?.id == enriched.id) {
            state = state.copyWith(currentTrack: enriched);
            _audioHandler?.updateMediaTrack(enriched);
          }
        }).catchError((_) {}),
      );
    }

    await _engine.load(track, autoPlay: true);
    if (epoch != _loadEpoch) return;
    state = state.copyWith(
      status: _engine.status,
      queueVersion: _queue.state.queueVersion,
    );
    _persistPlaybackSnapshot(immediate: true);
  }

  /// Toggles playback between playing and paused.
  Future<void> togglePlayPause() async {
    if (state.isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  /// Resumes playback.
  Future<void> play() async {
    if (state.currentTrack == null && _queue.state.isNotEmpty) {
      final current = _queue.state.currentTrack ?? _queue.state.tracks.first;
      await _loadAndPlay(current);
      return;
    }
    await _engine.play();
    state = state.copyWith(status: _engine.status);
    _persistPlaybackSnapshot(immediate: true);
  }

  /// Pauses playback.
  Future<void> pause() async {
    await _engine.pause();
    state = state.copyWith(status: _engine.status);
    _persistPlaybackSnapshot(immediate: true);
  }

  /// Stops playback.
  Future<void> stop() async {
    _isRestoringPlayback = false;
    ++_loadEpoch;
    await _engine.stop();
    state = state.copyWith(status: _engine.status);
    _persistPlaybackSnapshot(immediate: true);
  }

  /// Seeks to [position].
  Future<void> seek(Duration position) async {
    await _engine.seek(position);
    if (!_isRestoringPlayback) {
      state = state.copyWith(position: position);
      _persistPlaybackSnapshot(immediate: true);
    }
  }

  /// Advances to the next track in the queue or transitions to the next
  /// list when a Stellio cross-list repeat mode reaches the queue boundary.
  Future<void> skipNext() async {
    final nextTrack = _queue.next();
    if (nextTrack != null) {
      await _loadAndPlay(nextTrack);
      return;
    }

    final activeRepeat = _queue.state.repeatMode;
    final ctx = _queue.state.queueContext;
    if (activeRepeat.jumpsToNextList && _listNavigator != null && ctx != null) {
      final transition = await _listNavigator.nextList(
        ctx,
        wrapToFirst: activeRepeat == NexaRepeatMode.nextListRepeatFirst,
      );
      if (transition != null && transition.tracks.isNotEmpty) {
        _queue.setQueue(
          transition.tracks,
          initialIndex: transition.initialIndex,
          queueContext: transition.context,
        );
        final next = _queue.state.currentTrack ??
            transition.tracks[transition.initialIndex];
        await _loadAndPlay(next);
        return;
      }
    }

    await stop();
  }

  /// Skips directly to the track at [index] in the active queue and plays it.
  Future<void> skipToIndex(int index) async {
    final targetTrack = _queue.skipToIndex(index);
    if (targetTrack != null) {
      await _loadAndPlay(targetTrack);
    }
  }

  /// Inserts [track] immediately following the currently active track in queue.
  void addNext(Track track) {
    _queue.addNext(track);
  }

  /// Appends [track] to the end of the active queue.
  void addTrack(Track track) {
    _queue.addTrack(track);
  }

  /// Returns to previous track or previous list (in cross-list modes), or
  /// restarts current track if elapsed > 3s.
  Future<void> skipPrevious() async {
    if (state.position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }

    final prevTrack = _queue.previous();
    if (prevTrack != null) {
      await _loadAndPlay(prevTrack);
      return;
    }

    final activeRepeat = _queue.state.repeatMode;
    final ctx = _queue.state.queueContext;
    if (activeRepeat.jumpsToNextList && _listNavigator != null && ctx != null) {
      final transition = await _listNavigator.previousList(
        ctx,
        wrapToLast: activeRepeat == NexaRepeatMode.nextListRepeatFirst,
      );
      if (transition != null && transition.tracks.isNotEmpty) {
        _queue.setQueue(
          transition.tracks,
          initialIndex: transition.initialIndex,
          queueContext: transition.context,
        );
        final prev = _queue.state.currentTrack ??
            transition.tracks[transition.initialIndex];
        await _loadAndPlay(prev);
        return;
      }
    }

    await seek(Duration.zero);
  }

  /// Updates queue progression mode (legacy enum support).
  void setPlaybackMode(PlaybackMode mode) {
    _queue.setMode(mode);
    final updated = _queue.state;
    state = state.copyWith(
      playbackMode: updated.mode,
      repeatMode: updated.repeatMode,
      isShuffled: updated.isShuffled,
    );
    unawaited(
      _storageService?.setString(
        StorageKeys.repeatMode,
        updated.repeatMode.storageValue,
      ),
    );
    unawaited(
      _storageService?.setBool(
        StorageKeys.shuffleEnabled,
        updated.isShuffled,
      ),
    );
  }

  /// Toggles shuffle independently without altering the active 5-mode repeat setting.
  void toggleShuffle() {
    final nextShuffle = !state.isShuffled;
    _queue.setShuffle(nextShuffle);
    final updated = _queue.state;
    state = state.copyWith(
      isShuffled: updated.isShuffled,
      repeatMode: updated.repeatMode,
      playbackMode: updated.mode,
    );
    unawaited(
      _storageService?.setBool(
        StorageKeys.shuffleEnabled,
        updated.isShuffled,
      ),
    );
  }

  /// Directly selects a Stellio 5-mode repeat setting and persists it cleanly
  /// without disturbing active shuffle state or re-triggering track playback.
  void setRepeatMode(NexaRepeatMode repeatMode) {
    _queue.setRepeatMode(repeatMode);
    final updated = _queue.state;
    state = state.copyWith(
      repeatMode: updated.repeatMode,
      isShuffled: updated.isShuffled,
      playbackMode: updated.mode,
    );
    unawaited(
      _storageService?.setString(
        StorageKeys.repeatMode,
        repeatMode.storageValue,
      ),
    );
  }

  /// Cycles sequentially through all 5 Stellio repeat modes:
  /// stopOnLastTrack -> repeatList -> repeatSelectedTrack -> nextListStopOnLast -> nextListRepeatFirst.
  void cycleRepeatMode() {
    setRepeatMode(state.repeatMode.nextMode);
  }

  /// Updates playback volume.
  Future<void> setVolume(double volume) async {
    await _engine.setVolume(volume);
  }

  /// Updates playback speed.
  Future<void> setSpeed(double speed) async {
    await _engine.setSpeed(speed);
  }

  void _maybeRecordPlayCount({bool forceOnCompletion = false}) {
    if (_recordedPlayEpoch == _loadEpoch) return;
    final track = state.currentTrack;
    if (track == null || _tracksRepository == null) return;

    final durationMs = state.duration.inMilliseconds > 0
        ? state.duration.inMilliseconds
        : track.duration.inMilliseconds;
    final posMs = state.position.inMilliseconds;

    final reached30Sec = posMs >= 30000;
    final reached30Pct = durationMs > 0 && posMs >= (durationMs * 0.30).round();
    if (forceOnCompletion || reached30Sec || reached30Pct) {
      _recordedPlayEpoch = _loadEpoch;
      try {
        unawaited(_tracksRepository.incrementPlayCount(track.id));
      } catch (_) {}
    }
  }

  /// Refreshes metadata and cover URI for an edited [updatedTrack] across queue & state.
  void refreshTrack(Track updatedTrack) {
    _queue.updateTrack(updatedTrack);
    if (state.currentTrack?.id == updatedTrack.id) {
      state = state.copyWith(currentTrack: updatedTrack);
      _audioHandler?.updateMediaTrack(updatedTrack);
    }
  }

  /// Toggles favorite status on [track], persisting to repository and syncing UI.
  Future<void> toggleFavorite([Track? targetTrack]) async {
    final track = targetTrack ?? state.currentTrack;
    if (track == null) return;

    final updatedTrack = track.copyWith(isFavorite: !track.isFavorite);

    if (_tracksRepository != null) {
      await _tracksRepository.toggleFavorite(track.id);
    }
    _syncBus?.notifyChanged();

    if (state.currentTrack?.id == track.id) {
      _queue.updateTrack(updatedTrack);
      state = state.copyWith(currentTrack: updatedTrack);
      _audioHandler?.updateMediaTrack(updatedTrack);
    }
  }

  /// Activates a sleep timer for [duration] which pauses playback when reached.
  void startSleepTimer(Duration duration) {
    _sleepTimer.start(
      duration,
      fadeOut: true,
      onCompleted: () => pause(),
    );
  }

  /// Cancels active sleep timer.
  void cancelSleepTimer() {
    _sleepTimer.cancel();
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _subscriptions.clear();
    super.dispose();
  }
}
