import 'dart:async';
import 'package:flutter/material.dart';
import 'package:nexa_player/core/constants/app_constants.dart';
import 'package:nexa_player/core/design_system/app_spacing.dart';
import 'package:nexa_player/core/design_system/app_typography.dart';
import 'package:nexa_player/core/design_system/glass_tokens.dart';
import 'package:nexa_player/core/di/injection.dart';
import 'package:nexa_player/core/services/update/app_update_service.dart';
import 'package:nexa_player/shared/services/storage/storage_service.dart';
import 'package:nexa_player/shared/widgets/branding/nexa_animated_logo.dart';
import 'package:nexa_player/shared/widgets/feedback/app_dialog.dart';
import 'package:nexa_player/shared/widgets/feedback/app_update_dialog.dart';
import 'package:nexa_player/shared/widgets/glass/glass_app_bar.dart';
import 'package:nexa_player/shared/widgets/glass/glass_card.dart';
import '../widgets/settings_tiles.dart';

/// About screen showcasing app version, changelog, audiophile tech stack, and open source licenses.
class AboutSettingsScreen extends StatelessWidget {
  const AboutSettingsScreen({super.key});

  void _showChangelog(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    showDialog<void>(
      context: context,
      builder: (ctx) => AppDialog(
        title: 'Release Changelog',
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Version ${AppConstants.appVersionName} — "${AppConstants.appEdition}"',
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '• Compact 30dp folder breadcrumb navigation strip with quick root navigation.\n'
                '• Equalizer band slider sizing and rotary knob accessibility semantics improvements.\n'
                '• Updated UI showcase screenshots.\n'
                '• Rebranded to Navara (نوارا) with new bold emerald logo, transparent in-app mark, crisp SVG, adaptive icons & status-bar icon.\n'
                '• In-app GitHub Release update notifier with Play Protect-safe browser APK download.\n'
                '• Automatic ABI-matched APK selection (arm64-v8a / armeabi-v7a / x86_64 / universal) with zero extra permissions.\n'
                '• Manual "Check for Updates" tile and clickable GitHub repository link in About Navara.\n'
                '• Fixed Jump-to-Playing scroll calibration from above & below the active track, and accurate chip auto-hide.\n'
                '• Lockscreen player stays pinned across pause/next/prev and dismisses smoothly via swipe-up.',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.5,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _checkForUpdates(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Checking for updates...'),
        duration: Duration(seconds: 2),
      ),
    );

    final service = AppUpdateService(
      storage: getIt.isRegistered<IStorageService>()
          ? getIt<IStorageService>()
          : null,
    );
    final result = await service.checkForUpdate(force: true);
    if (!context.mounted) return;
    messenger.hideCurrentSnackBar();

    switch (result.status) {
      case AppUpdateStatus.updateAvailable:
        final release = result.release;
        if (release == null) return;
        await AppUpdateDialog.show(
          context,
          release: release,
          onDownload: () => unawaited(service.openDownload(release)),
          onSkipVersion: () => unawaited(service.dismissVersion(release.version)),
        );
      case AppUpdateStatus.upToDate:
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'You are on the latest version (v${AppConstants.appVersionName}).',
            ),
          ),
        );
      case AppUpdateStatus.failed:
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Could not check for updates. Please check your internet connection.',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: const GlassAppBar(
        titleText: 'About Navara',
      ),
      body: ListView(
        padding: nexaScrollPadding(context, horizontal: 16.0, top: 100.0),
        children: [
          // Branding Hero Card
          GlassCard(
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.xl,
              horizontal: AppSpacing.lg,
            ),
            borderRadius: BorderRadius.circular(GlassTokens.radiusMedium),
            child: Column(
              children: [
                const NexaAnimatedLogo(
                  size: 84,
                  mode: NexaLogoAnimationMode.playing,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'NAVARA',
                  style: AppTypography.headlineMedium.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'The Definitive Audiophile Music Experience',
                  style: AppTypography.bodySmall.copyWith(
                    color: colorScheme.onSurface.withOpacity(0.75),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(GlassTokens.radiusSmall),
                    border: Border.all(
                      color: colorScheme.primary.withOpacity(0.32),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    'v${AppConstants.appVersionName} (Build ${AppConstants.appBuildNumber} · ${AppConstants.appEdition})',
                    style: AppTypography.labelSmall.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Details & Links
          SettingsGroupCard(
            title: 'Information & Legal',
            children: [
              SettingsActionTile(
                key: const ValueKey('about_check_updates_tile'),
                title: 'Check for Updates',
                subtitle: 'Check GitHub Releases for a newer APK',
                icon: Icons.system_update_rounded,
                iconColor: colorScheme.primary,
                onTap: () => _checkForUpdates(context),
              ),
              SettingsActionTile(
                title: 'Release Changelog',
                subtitle: 'View changes and new features in this release',
                icon: Icons.history_edu_rounded,
                iconColor: colorScheme.primary,
                onTap: () => _showChangelog(context),
              ),
              SettingsActionTile(
                title: 'Open Source Licenses',
                subtitle: 'Software libraries powering Navara',
                icon: Icons.gavel_rounded,
                iconColor: colorScheme.secondary,
                onTap: () {
                  showLicensePage(
                    context: context,
                    applicationName: AppConstants.appName,
                    applicationVersion:
                        'v${AppConstants.appVersionName} (Build ${AppConstants.appBuildNumber})',
                  );
                },
              ),
              SettingsActionTile(
                title: 'Audio Engine Specifications',
                subtitle: '32-bit Float, Pure Dart DSP, ReplayGain 2.0, LRCLIB API',
                icon: Icons.memory_rounded,
                iconColor: colorScheme.tertiary,
                onTap: () {},
              ),
              SettingsActionTile(
                title: 'Project Repository & GitHub',
                subtitle: 'github.com/AlirezaAbd-dev/NEXA-Player',
                icon: Icons.code_rounded,
                iconColor: colorScheme.primary,
                onTap: () => unawaited(
                  AppUpdateService.openExternalUrl(
                    'https://github.com/AlirezaAbd-dev/NEXA-Player',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
