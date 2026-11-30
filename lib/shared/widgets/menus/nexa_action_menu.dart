import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nexa_player/core/design_system/app_spacing.dart';
import 'package:nexa_player/core/design_system/app_typography.dart';
import 'package:nexa_player/core/design_system/glass_tokens.dart';
import 'package:nexa_player/shared/widgets/surfaces/nexa_surface.dart';

/// Descriptor for an action item inside [NexaActionMenuButton].
class NexaMenuOption<T> {
  const NexaMenuOption({
    required this.value,
    required this.label,
    required this.icon,
    this.key,
    this.isSelected = false,
    this.trailing,
    this.isDestructive = false,
  });

  final T value;
  final String label;
  final IconData icon;
  final Key? key;
  final bool isSelected;
  final Widget? trailing;
  final bool isDestructive;
}

/// Modern NEXA design-system floating action menu button replacing native
/// Material [PopupMenuButton] dropdowns with a frosted [NexaSurface] card,
/// tinted icon pills, crisp typography, and smooth spring-like entrance.
class NexaActionMenuButton<T> extends StatelessWidget {
  const NexaActionMenuButton({
    super.key,
    required this.options,
    required this.onSelected,
    this.icon = const Icon(Icons.more_vert, size: 22.0),
    this.tooltip,
    this.onOpened,
    this.headerTitle,
    this.headerSubtitle,
    this.menuWidth = 236.0,
    this.constraints = const BoxConstraints(minWidth: 48.0, minHeight: 48.0),
    this.padding = EdgeInsets.zero,
  });

  final List<NexaMenuOption<T>> options;
  final ValueChanged<T> onSelected;
  final Widget icon;
  final String? tooltip;
  final VoidCallback? onOpened;
  final String? headerTitle;
  final String? headerSubtitle;
  final double menuWidth;
  final BoxConstraints constraints;
  final EdgeInsetsGeometry padding;

  Future<void> _openMenu(BuildContext context) async {
    onOpened?.call();
    HapticFeedback.selectionClick();

    final renderBox = context.findRenderObject() as RenderBox?;
    final overlayBox =
        Overlay.maybeOf(context)?.context.findRenderObject() as RenderBox?;
    Rect? anchorRect;
    if (renderBox != null && renderBox.hasSize) {
      final offset = renderBox.localToGlobal(Offset.zero, ancestor: overlayBox);
      anchorRect = offset & renderBox.size;
    }

    final selected = await showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withOpacity(0.28),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogCtx, _, __) {
        return _NexaFloatingMenuOverlay<T>(
          anchorRect: anchorRect,
          options: options,
          headerTitle: headerTitle,
          headerSubtitle: headerSubtitle,
          menuWidth: menuWidth,
        );
      },
      transitionBuilder: (dialogCtx, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
            alignment: Alignment.topRight,
            child: child,
          ),
        );
      },
    );

    if (selected != null) {
      onSelected(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: icon,
      tooltip: tooltip,
      constraints: constraints,
      padding: padding,
      onPressed: () => _openMenu(context),
    );
  }
}

class _NexaFloatingMenuOverlay<T> extends StatelessWidget {
  const _NexaFloatingMenuOverlay({
    required this.anchorRect,
    required this.options,
    required this.headerTitle,
    required this.headerSubtitle,
    required this.menuWidth,
  });

  final Rect? anchorRect;
  final List<NexaMenuOption<T>> options;
  final String? headerTitle;
  final String? headerSubtitle;
  final double menuWidth;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screenSize = media.size;
    final safePadding = media.padding;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final tokens = NexaSurfaceTokens.of(context);

    final effectiveWidth = math.min(menuWidth, screenSize.width - 24.0);
    const itemHeight = 46.0;
    final headerHeight = (headerTitle != null && headerTitle!.isNotEmpty)
        ? 52.0
        : 0.0;
    final estimatedHeight =
        math.min(screenSize.height - safePadding.vertical - 32.0,
            headerHeight + (options.length * itemHeight) + 16.0);

    double left = (screenSize.width - effectiveWidth) - 12.0;
    double top = safePadding.top + 16.0;

    if (anchorRect != null) {
      final isRtl = Directionality.of(context) == TextDirection.rtl;
      left = isRtl
          ? anchorRect!.left
          : anchorRect!.right - effectiveWidth;
      left = left.clamp(
        12.0,
        math.max(12.0, screenSize.width - effectiveWidth - 12.0),
      );

      final spaceBelow =
          screenSize.height - safePadding.bottom - anchorRect!.bottom - 12.0;
      if (spaceBelow >= estimatedHeight ||
          spaceBelow >= anchorRect!.top - safePadding.top) {
        top = anchorRect!.bottom + 6.0;
      } else {
        top = anchorRect!.top - estimatedHeight - 6.0;
      }
      top = top.clamp(
        safePadding.top + 12.0,
        math.max(
          safePadding.top + 12.0,
          screenSize.height - safePadding.bottom - estimatedHeight - 12.0,
        ),
      );
    }

    return Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          width: effectiveWidth,
          child: Material(
            color: Colors.transparent,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(GlassTokens.radiusMedium),
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: GlassTokens.blurStandard,
                  sigmaY: GlassTokens.blurStandard,
                ),
                child: NexaSurface(
                  tier: NexaSurfaceTier.l3,
                  borderRadius:
                      BorderRadius.circular(GlassTokens.radiusMedium),
                  padding: const EdgeInsets.symmetric(vertical: 6.0),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius:
                          BorderRadius.circular(GlassTokens.radiusMedium),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.45 : 0.14),
                          blurRadius: 24.0,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    constraints: BoxConstraints(
                      maxHeight:
                          screenSize.height - safePadding.vertical - 32.0,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (headerTitle != null &&
                              headerTitle!.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                14.0,
                                8.0,
                                14.0,
                                8.0,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    headerTitle!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelLarge.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: colorScheme.onSurface,
                                    ),
                                  ),
                                  if (headerSubtitle != null &&
                                      headerSubtitle!.isNotEmpty) ...[
                                    const SizedBox(height: 2.0),
                                    Text(
                                      headerSubtitle!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.labelSmall.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Divider(
                              height: 1.0,
                              color: tokens.onL0.withOpacity(0.08),
                            ),
                            const SizedBox(height: 4.0),
                          ],
                          for (final option in options)
                            InkWell(
                              key: option.key,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                Navigator.of(context).pop(option.value);
                              },
                              borderRadius: BorderRadius.circular(12.0),
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 6.0,
                                  vertical: 1.5,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8.0,
                                  vertical: 7.0,
                                ),
                                decoration: BoxDecoration(
                                  color: option.isSelected
                                      ? colorScheme.primary.withOpacity(0.14)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12.0),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 30.0,
                                      height: 30.0,
                                      decoration: BoxDecoration(
                                        color: option.isDestructive
                                            ? colorScheme.error
                                                .withOpacity(0.14)
                                            : (option.isSelected
                                                ? colorScheme.primary
                                                    .withOpacity(0.18)
                                                : colorScheme.primary
                                                    .withOpacity(0.10)),
                                        borderRadius:
                                            BorderRadius.circular(9.0),
                                      ),
                                      child: Icon(
                                        option.icon,
                                        size: 17.0,
                                        color: option.isDestructive
                                            ? colorScheme.error
                                            : colorScheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Text(
                                        option.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            AppTypography.bodyMedium.copyWith(
                                          color: option.isDestructive
                                              ? colorScheme.error
                                              : (option.isSelected
                                                  ? colorScheme.primary
                                                  : colorScheme.onSurface),
                                          fontWeight: option.isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                    if (option.trailing != null) ...[
                                      const SizedBox(width: 6.0),
                                      option.trailing!,
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
