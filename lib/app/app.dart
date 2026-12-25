import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/di/injection.dart';
import '../core/l10n/locale_controller.dart';
import '../core/services/session/session_tab_state_helper.dart';
import '../core/services/update/app_update_service.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/theme_controller.dart';
import '../features/player/data/services/lockscreen_service.dart';
import '../features/player/presentation/providers/player_providers.dart';
import '../features/settings/presentation/providers/settings_providers.dart';
import '../l10n/generated/app_localizations.dart';
import '../shared/services/storage/storage_service.dart';
import '../shared/widgets/feedback/app_update_dialog.dart';
import 'router.dart';
import 'routes.dart';

/// Root application widget for NEXA Player.
///
/// Reactively rebuilds whenever [themeControllerProvider] updates, applying
/// the selected preset or custom HSL theme with dynamic dark/light brightness,
/// and opens [NowPlayingScreen] when the user taps the OS media notification.
class NexaPlayerApp extends ConsumerStatefulWidget {
  const NexaPlayerApp({super.key});

  @override
  ConsumerState<NexaPlayerApp> createState() => _NexaPlayerAppState();
}

class _NexaPlayerAppState extends ConsumerState<NexaPlayerApp> {
  StreamSubscription<bool>? _notificationClickSub;
  AppLifecycleListener? _lifecycleListener;

  void _flushSession() {
    if (!mounted) return;
    unawaited(ref.read(playerNotifierProvider.notifier).flushSession());
  }

  void _restorePendingOverlayRoute({int attempt = 0}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final service = activeSessionService;
      if (service == null) return;
      if (appRouter.routerDelegate.navigatorKey.currentState == null) {
        if (attempt < 5) {
          _restorePendingOverlayRoute(attempt: attempt + 1);
        }
        return;
      }
      final pending = service.consumePendingPushedRoute();
      if (pending != null) {
        final config = appRouter.routerDelegate.currentConfiguration;
        final currentPath = config.matches.isNotEmpty
            ? config.last.matchedLocation
            : config.uri.path;
        if (currentPath != pending.route) {
          appRouter.push(pending.route, extra: pending.extra);
        }
      }
    });
  }

  void _scheduleStartupUpdateCheck() {
    if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      return;
    }
    unawaited(
      Future<void>.delayed(const Duration(seconds: 2)).then((_) async {
        if (!mounted) return;
        final service = AppUpdateService(
          storage: getIt.isRegistered<IStorageService>()
              ? getIt<IStorageService>()
              : null,
        );
        final result = await service.checkForUpdate();
        if (!mounted ||
            result.status != AppUpdateStatus.updateAvailable ||
            result.release == null) {
          return;
        }
        final navContext = appRouter.routerDelegate.navigatorKey.currentContext;
        if (navContext == null || !navContext.mounted) return;
        final release = result.release!;
        await AppUpdateDialog.show(
          navContext,
          release: release,
          onDownload: () => unawaited(service.openDownload(release)),
          onSkipVersion: () => unawaited(service.dismissVersion(release.version)),
        );
      }),
    );
  }

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onInactive: _flushSession,
      onPause: _flushSession,
      onHide: _flushSession,
      onDetach: _flushSession,
    );
    _restorePendingOverlayRoute();
    _scheduleStartupUpdateCheck();
    _notificationClickSub = AudioService.notificationClicked.listen((clicked) {
      if (!clicked || !mounted) return;
      final currentPath = appRouter.state.uri.path;
      if (currentPath != AppRoutes.player) {
        appRouter.push(AppRoutes.player);
      }
    });
    LockscreenService.registerOpenHandler(() {
      if (!mounted) return;
      final playerState = ref.read(playerNotifierProvider);
      if (playerState.currentTrack == null) return;
      final currentPath = appRouter.state.uri.path;
      if (currentPath != AppRoutes.lockscreen) {
        appRouter.push(AppRoutes.lockscreen);
      }
    });
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    LockscreenService.unregisterOpenHandler();
    _notificationClickSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeState = ref.watch(themeControllerProvider);
    final localePref = ref.watch(localeControllerProvider);
    final lockscreenEnabled = ref.watch(
      notificationSettingsProvider.select((s) => s.lockScreenPlayer),
    );
    final isPlaying = ref.watch(isPlayingProvider);
    unawaited(
      LockscreenService.syncConfig(
        enabled: lockscreenEnabled,
        isPlaying: isPlaying,
      ),
    );
    final systemBrightness = MediaQuery.platformBrightnessOf(context);
    final isFarsi = localePref == AppLocalePreference.fa ||
        (localePref == AppLocalePreference.system &&
            WidgetsBinding.instance.platformDispatcher.locale.languageCode ==
                'fa');

    final effectiveTheme = AppTheme.buildTheme(
      preset: themeState.preset,
      mode: themeState.themeMode,
      systemBrightness: systemBrightness,
      customPrimary: themeState.customTheme?.primaryColor,
      customSurface: themeState.customTheme?.surfaceColor,
      customBackground: themeState.customTheme?.scaffoldBackgroundColor,
      fontFamily: isFarsi ? 'Vazirmatn' : null,
    );

    return MaterialApp.router(
      title: 'NEXA Player',
      debugShowCheckedModeBanner: false,
      theme: effectiveTheme,
      locale: localePref.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      localeResolutionCallback: resolveNexaLocale,
      routerConfig: appRouter,
      builder: (context, child) {
        return MediaQuery(
          // WCAG large text accessibility: ensure text scaling is clamped to safe bounds [0.85, 2.0]
          data: MediaQuery.of(context).copyWith(
            textScaler: MediaQuery.textScalerOf(context).clamp(
              minScaleFactor: 0.85,
              maxScaleFactor: 2.0,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
