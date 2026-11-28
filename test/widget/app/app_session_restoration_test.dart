import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_player/app/app.dart';
import 'package:nexa_player/app/router.dart';
import 'package:nexa_player/app/routes.dart';
import 'package:nexa_player/core/constants/phase2_keys.dart';
import 'package:nexa_player/core/di/injection.dart';
import 'package:nexa_player/core/services/session/app_session_persistence_service.dart';
import 'package:nexa_player/features/player/domain/entities/playback_state.dart';
import 'package:nexa_player/features/player/domain/services/audio_engine.dart';
import 'package:nexa_player/features/player/presentation/providers/player_providers.dart';
import 'package:nexa_player/shared/models/album.dart';
import 'package:nexa_player/shared/models/track.dart';
import 'package:nexa_player/shared/services/database/app_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _HeadlessAudioEngine implements IAudioEngine {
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

  @override
  Future<void> load(Track track, {bool autoPlay = true}) async {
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

void main() {
  group('End-to-End Cold Start App Session Restoration', () {
    tearDown(() async {
      resetAppRouter();
      await resetDependencies();
    });

    testWidgets(
      'restores active Folders tab, subfolder navigation stack, and paused track at saved position',
      (tester) async {
        tester.view.physicalSize = const Size(640 * 2.0, 960 * 2.0);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);

        SharedPreferences.setMockInitialValues({});
        late SharedPreferences prefs;
        await tester.runAsync(() async {
          prefs = await SharedPreferences.getInstance();
          await configureDependencies(
            sharedPreferences: prefs,
            appDatabase: AppDatabase.inMemory(),
            audioEngine: _HeadlessAudioEngine(),
            seedDemoData: true,
          );
        });
        resetAppRouter();

        await tester.pumpWidget(
          const ProviderScope(
            child: NexaPlayerApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Ensure Folders tab is scrolled into view and tap it
        final foldersTab = find.byKey(Phase2Keys.tabFolders);
        await tester.ensureVisible(foldersTab);
        await tester.pumpAndSettle();
        await tester.tap(foldersTab);
        await tester.pumpAndSettle();

        // Drill into Music (if shown at root) -> Pop folder
        final musicFinder = find.text('Music');
        if (musicFinder.evaluate().isNotEmpty) {
          await tester.tap(musicFinder.first);
          await tester.pumpAndSettle();
        }
        final popFinder = find.text('Pop').first;
        expect(popFinder, findsOneWidget);
        await tester.tap(popFinder);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('folder_breadcrumb_root')), findsOneWidget);

        // Tap Starboy inside folder view to start playback (use bounded pump since active track ticker animates continuously)
        final starboyTile = find.text('Starboy').first;
        await tester.tap(starboyTile);
        await tester.pump(const Duration(milliseconds: 250));

        // Seek to 65 seconds and flush session as happens on app close/background
        final element = tester.element(find.byKey(const ValueKey('shell_scaffold')));
        final container = ProviderScope.containerOf(element);
        final notifier = container.read(playerNotifierProvider.notifier);
        await tester.runAsync(() async {
          await notifier.seek(const Duration(seconds: 65));
          await notifier.flushSession();
        });

        // Tear down widget tree & DI (simulating OS process kill)
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        resetAppRouter();
        await tester.runAsync(() async {
          await resetDependencies();
          // Launch 2: Fresh DI + fresh NexaPlayerApp reading the same SharedPreferences
          await configureDependencies(
            sharedPreferences: prefs,
            appDatabase: AppDatabase.inMemory(),
            audioEngine: _HeadlessAudioEngine(),
            seedDemoData: true,
          );
        });
        resetAppRouter();

        await tester.pumpWidget(
          const ProviderScope(
            child: NexaPlayerApp(),
          ),
        );
        await tester.pumpAndSettle();

        // App must boot directly inside Folders > Pop without flashing Songs
        expect(find.byKey(const ValueKey('folder_breadcrumb_root')), findsOneWidget);
        expect(find.byKey(const ValueKey('folder_contents_list')), findsOneWidget);

        // Track & position restored cleanly in paused ready state
        final element2 = tester.element(find.byKey(const ValueKey('shell_scaffold')));
        final container2 = ProviderScope.containerOf(element2);
        final restoredState = container2.read(playerNotifierProvider);
        expect(restoredState.currentTrack?.title, 'Starboy');
        expect(restoredState.position.inSeconds, 65);
        expect(restoredState.isPlaying, isFalse);
      },
    );

    testWidgets(
      'restores Albums tab and pushed AlbumDetailScreen on restart with intact Back navigation',
      (tester) async {
        tester.view.physicalSize = const Size(640 * 2.0, 960 * 2.0);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);

        SharedPreferences.setMockInitialValues({});
        late SharedPreferences prefs;
        await tester.runAsync(() async {
          prefs = await SharedPreferences.getInstance();
          await configureDependencies(
            sharedPreferences: prefs,
            appDatabase: AppDatabase.inMemory(),
            audioEngine: _HeadlessAudioEngine(),
            seedDemoData: true,
          );
        });
        resetAppRouter();

        await tester.pumpWidget(
          const ProviderScope(
            child: NexaPlayerApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Albums tab and open Random Access Memories album detail
        await tester.tap(find.byKey(Phase2Keys.tabAlbums));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Random Access Memories').first);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('album_detail_screen')), findsOneWidget);

        // Flush state before process death
        final el = tester.element(find.byKey(const ValueKey('album_detail_screen')));
        await tester.runAsync(() async {
          await ProviderScope.containerOf(el)
              .read(playerNotifierProvider.notifier)
              .flushSession();
        });
        expect(
          getIt<AppSessionPersistenceService>().snapshot.navigation.pushedRoute,
          AppRoutes.albumDetail,
        );

        // Tear down & simulate cold restart
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        resetAppRouter();
        await tester.runAsync(() async {
          await resetDependencies();
          await configureDependencies(
            sharedPreferences: prefs,
            appDatabase: AppDatabase.inMemory(),
            audioEngine: _HeadlessAudioEngine(),
            seedDemoData: true,
          );
        });
        resetAppRouter();

        expect(
          getIt<AppSessionPersistenceService>().snapshot.navigation.pushedRoute,
          AppRoutes.albumDetail,
        );
        expect(
          getIt<AppSessionPersistenceService>().restoredDetailEntity,
          isA<Album>(),
        );

        await tester.pumpWidget(
          const ProviderScope(
            child: NexaPlayerApp(),
          ),
        );
        await tester.pumpAndSettle();

        // AlbumDetailScreen should reopen automatically on top of Albums tab
        expect(find.byKey(const ValueKey('album_detail_screen')), findsOneWidget);
        expect(find.text('Random Access Memories'), findsWidgets);

        // Popping returns cleanly to Albums tab underneath
        appRouter.pop();
        await tester.pumpAndSettle();
        expect(find.byKey(Phase2Keys.albumsGrid), findsOneWidget);
      },
    );
  });
}
