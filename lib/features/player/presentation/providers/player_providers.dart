import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/services/audio/audio_telemetry_service.dart';
import '../../../../core/services/library/library_sync_bus.dart';
import '../../../../core/services/session/app_session_persistence_service.dart';
import '../../../../shared/models/track.dart';
import '../../../../shared/services/storage/storage_service.dart';
import '../../../library/domain/repositories/tracks_repository.dart';
import '../../data/services/nexa_audio_handler.dart';
import '../../domain/entities/playback_state.dart';
import '../../domain/services/audio_engine.dart';
import '../../domain/services/playback_queue.dart';
import '../../domain/services/queue_list_navigator.dart';
import '../../domain/services/sleep_timer_service.dart';
import 'player_notifier.dart';

/// Exposes the active [IAudioEngine] instance from dependency injection.
final audioEngineProvider = Provider<IAudioEngine>((ref) {
  return getIt<IAudioEngine>();
});

/// Exposes the active [IPlaybackQueue] instance from dependency injection.
final playbackQueueProvider = Provider<IPlaybackQueue>((ref) {
  return getIt<IPlaybackQueue>();
});

/// Exposes the active [ISleepTimerService] instance from dependency injection.
final sleepTimerServiceProvider = Provider<ISleepTimerService>((ref) {
  return getIt<ISleepTimerService>();
});

/// Exposes optional [IQueueListNavigator] for cross-list Stellio repeat modes.
final queueListNavigatorProvider = Provider<IQueueListNavigator?>((ref) {
  return getIt.isRegistered<IQueueListNavigator>()
      ? getIt<IQueueListNavigator>()
      : null;
});

/// Stream provider for real-time queue state updates.
final playbackQueueStateStreamProvider = StreamProvider<PlaybackQueueState>((ref) {
  final queue = ref.watch(playbackQueueProvider);
  return queue.queueStream;
});

/// Stream provider for remaining sleep timer duration.
final sleepTimerRemainingProvider = StreamProvider<Duration?>((ref) {
  final timer = ref.watch(sleepTimerServiceProvider);
  return timer.remainingStream;
});

/// Main PlayerNotifier provider governing active player state and controls.
final playerNotifierProvider =
    StateNotifierProvider<PlayerNotifier, PlaybackState>((ref) {
  final engine = ref.watch(audioEngineProvider);
  final queue = ref.watch(playbackQueueProvider);
  final sleepTimer = ref.watch(sleepTimerServiceProvider);
  final tracksRepo = getIt.isRegistered<ITracksRepository>()
      ? getIt<ITracksRepository>()
      : null;
  final listNavigator = ref.watch(queueListNavigatorProvider);
  final storage = getIt.isRegistered<IStorageService>()
      ? getIt<IStorageService>()
      : null;
  final telemetry = getIt.isRegistered<IAudioTelemetryService>()
      ? getIt<IAudioTelemetryService>()
      : null;
  final syncBus = getIt.isRegistered<LibrarySyncBus>()
      ? getIt<LibrarySyncBus>()
      : null;
  final audioHandler = getIt.isRegistered<NexaAudioHandler>()
      ? getIt<NexaAudioHandler>()
      : null;
  final sessionService = getIt.isRegistered<AppSessionPersistenceService>()
      ? getIt<AppSessionPersistenceService>()
      : null;

  return PlayerNotifier(
    engine: engine,
    queue: queue,
    sleepTimer: sleepTimer,
    tracksRepository: tracksRepo,
    listNavigator: listNavigator,
    storageService: storage,
    telemetryService: telemetry,
    syncBus: syncBus,
    audioHandler: audioHandler,
    sessionService: sessionService,
  );
});

/// Selected provider for currently playing track.
final currentTrackProvider = Provider<Track?>((ref) {
  return ref.watch(playerNotifierProvider.select((s) => s.currentTrack));
});

/// Selected provider for whether audio is actively playing.
final isPlayingProvider = Provider<bool>((ref) {
  return ref.watch(playerNotifierProvider.select((s) => s.isPlaying));
});

/// Selected provider for current playback progress ratio (0.0 to 1.0).
final playbackProgressProvider = Provider<double>((ref) {
  return ref.watch(playerNotifierProvider.select((s) => s.progress));
});

/// Selected provider for legacy playback mode.
final playbackModeProvider = Provider<PlaybackMode>((ref) {
  return ref.watch(playerNotifierProvider.select((s) => s.playbackMode));
});

/// Selected provider for Stellio 5-mode repeat setting.
final repeatModeProvider = Provider<NexaRepeatMode>((ref) {
  return ref.watch(playerNotifierProvider.select((s) => s.repeatMode));
});
