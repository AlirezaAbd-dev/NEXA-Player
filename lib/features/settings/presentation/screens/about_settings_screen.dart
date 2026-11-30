import 'package:flutter/material.dart';
import 'package:nexa_player/core/constants/app_constants.dart';
import 'package:nexa_player/core/design_system/app_spacing.dart';
import 'package:nexa_player/core/design_system/app_typography.dart';
import 'package:nexa_player/core/design_system/glass_tokens.dart';
import 'package:nexa_player/shared/widgets/branding/nexa_animated_logo.dart';
import 'package:nexa_player/shared/widgets/feedback/app_dialog.dart';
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
                '• Lockscreen player stays pinned across pause/next/prev and dismisses smoothly via swipe-up.\n'
                '• Fixed Jump-to-Playing scroll accuracy and Now Playing Full Art (3rd layout) mode.\n'
                '• Enlarged launcher icon and top status-bar notification logo.\n'
                '• Modern frosted NEXA action menus replacing native dropdowns.\n'
                '• Redesigned library top section tabs, compact Songs header, and stronger active track highlight.\n'
                '• Fixed cover artwork loading queue/caching and Songs tab scroll-to-top reset.',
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: const GlassAppBar(
        titleText: 'About NEXA',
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
                  size: 72,
                  mode: NexaLogoAnimationMode.playing,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'NEXA PLAYER',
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
                title: 'Release Changelog',
                subtitle: 'View changes and new features in this release',
                icon: Icons.history_edu_rounded,
                iconColor: colorScheme.primary,
                onTap: () => _showChangelog(context),
              ),
              SettingsActionTile(
                title: 'Open Source Licenses',
                subtitle: 'Software libraries powering NEXA Player',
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
                onTap: () {},
              ),
            ],
          ),
        ],
      ),
    );
  }
}
