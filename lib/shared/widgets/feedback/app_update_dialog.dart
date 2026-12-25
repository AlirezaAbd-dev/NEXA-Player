import 'package:flutter/material.dart';
import 'package:nexa_player/core/constants/app_constants.dart';
import 'package:nexa_player/core/design_system/app_spacing.dart';
import 'package:nexa_player/core/design_system/app_typography.dart';
import 'package:nexa_player/core/design_system/glass_tokens.dart';
import 'package:nexa_player/core/services/update/app_update_service.dart';
import 'package:nexa_player/shared/widgets/feedback/app_dialog.dart';

/// Frosted dialog notifying the user about a newer GitHub Release APK and
/// opening the download link in the browser.
class AppUpdateDialog extends StatelessWidget {
  const AppUpdateDialog({
    super.key,
    required this.release,
    required this.onDownload,
    this.onSkipVersion,
    this.currentVersion = AppConstants.appVersionName,
  });

  final AppReleaseInfo release;
  final VoidCallback onDownload;
  final VoidCallback? onSkipVersion;
  final String currentVersion;

  static Future<void> show(
    BuildContext context, {
    required AppReleaseInfo release,
    required VoidCallback onDownload,
    VoidCallback? onSkipVersion,
    String currentVersion = AppConstants.appVersionName,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => AppUpdateDialog(
        release: release,
        onDownload: onDownload,
        onSkipVersion: onSkipVersion,
        currentVersion: currentVersion,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final notes = release.releaseNotes.isNotEmpty
        ? release.releaseNotes
        : 'A new version of NEXA Player is available to download.';

    return AppDialog(
      title: 'Update Available',
      icon: Icons.system_update_rounded,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: colorScheme.primary.withOpacity(0.14),
              borderRadius: BorderRadius.circular(GlassTokens.radiusSmall),
            ),
            child: Text(
              'v$currentVersion → v${release.version}',
              style: AppTypography.labelMedium.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 200),
            child: SingleChildScrollView(
              child: Text(
                notes,
                style: AppTypography.bodySmall.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Download opens in your browser so you can scan and install the APK.',
            style: AppTypography.labelSmall.copyWith(
              color: colorScheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onSkipVersion != null)
                  TextButton(
                    key: const ValueKey('update_skip_btn'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      onSkipVersion!();
                    },
                    child: const Text('Skip'),
                  ),
                TextButton(
                  key: const ValueKey('update_later_btn'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Later'),
                ),
                FilledButton.icon(
                  key: const ValueKey('update_download_btn'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    onDownload();
                  },
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text('Download APK'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
