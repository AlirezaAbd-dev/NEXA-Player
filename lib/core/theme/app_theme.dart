import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import '../design_system/app_typography.dart';
import '../design_system/nexa_surface_tokens.dart';
import 'color_palettes.dart';
import 'theme_preset.dart';

/// Central ThemeData builder for NEXA Player.
///
/// Integrates Material 3 and FlexColorScheme 8.0.2 to construct beautiful,
/// high-fidelity, contrast-compliant theme data for all presets and custom HSL themes.
abstract final class AppTheme {
  AppTheme._();

  /// Builds a [ThemeData] instance according to preset, mode, and optional custom colors.
  static ThemeData buildTheme({
    required ThemePreset preset,
    required ThemeMode mode,
    Brightness systemBrightness = Brightness.dark,
    Color? customPrimary,
    Color? customSurface,
    Color? customBackground,
    String? fontFamily,
  }) {
    final effectiveBrightness = switch (mode) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => systemBrightness,
    };

    return effectiveBrightness == Brightness.dark
        ? dark(
            preset: preset,
            customPrimary: customPrimary,
            customSurface: customSurface,
            customBackground: customBackground,
            fontFamily: fontFamily,
          )
        : light(
            preset: preset,
            customPrimary: customPrimary,
            customSurface: customSurface,
            customBackground: customBackground,
            fontFamily: fontFamily,
          );
  }

  /// Builds light [ThemeData] for a preset or custom palette.
  static ThemeData light({
    ThemePreset preset = ThemePreset.nexaEmerald,
    Color? customPrimary,
    Color? customSurface,
    Color? customBackground,
    String? fontFamily,
  }) {
    if (preset == ThemePreset.custom && customPrimary != null) {
      return _buildCustomTheme(
        primary: customPrimary,
        surface: customSurface ?? const Color(0xFFFFFFFF),
        background: customBackground ?? const Color(0xFFF5F7F8),
        brightness: Brightness.light,
        fontFamily: fontFamily,
      );
    }

    final palette = AppColorPalettes.getPalette(preset);
    final surfaceTokens = NexaSurfaceTokens.light(
      accent: palette.lightScheme.primary,
      seedTint: customPrimary,
    );

    final baseTheme = FlexThemeData.light(
      colors: palette.lightScheme,
      scaffoldBackground: palette.lightScaffold,
      surface: palette.lightSurface,
      appBarElevation: 0.0,
      useMaterial3: true,
      fontFamily: fontFamily,
      textTheme: AppTypography.createTextTheme(surfaceTokens.onL0),
      subThemesData: _subThemesData(),
      visualDensity: VisualDensity.standard,
    );
    final onPrimary = surfaceTokens.onL4;

    return baseTheme.copyWith(
      cardColor: palette.lightCard,
      scaffoldBackgroundColor: palette.lightScaffold,
      dividerColor: const Color(0x1A0F172A),
      colorScheme: baseTheme.colorScheme.copyWith(
        onPrimary: onPrimary,
        onSurface: const Color(0xFF09090B),
        onSurfaceVariant: const Color(0xFF52525B),
      ),
      inputDecorationTheme: _buildInputDecorationTheme(
        surfaceTokens: surfaceTokens,
        primary: palette.lightScheme.primary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return onPrimary;
          }
          return const Color(0xFF52525B);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.lightScheme.primary;
          }
          return const Color(0x2E0F172A);
        }),
      ),
      extensions: [surfaceTokens],
    );
  }

  /// Builds dark [ThemeData] for a preset or custom palette.
  static ThemeData dark({
    ThemePreset preset = ThemePreset.nexaEmerald,
    Color? customPrimary,
    Color? customSurface,
    Color? customBackground,
    String? fontFamily,
  }) {
    if (preset == ThemePreset.custom && customPrimary != null) {
      return _buildCustomTheme(
        primary: customPrimary,
        surface: customSurface ?? const Color(0xFF13161C),
        background: customBackground ?? const Color(0xFF0B0D11),
        brightness: Brightness.dark,
        fontFamily: fontFamily,
      );
    }

    final palette = AppColorPalettes.getPalette(preset);
    final surfaceTokens = palette.isOledBlack
        ? NexaSurfaceTokens.pureBlack(accent: palette.darkScheme.primary)
        : NexaSurfaceTokens.dark(
            accent: palette.darkScheme.primary,
            seedTint: customPrimary,
          );

    final baseTheme = FlexThemeData.dark(
      colors: palette.darkScheme,
      scaffoldBackground: palette.darkScaffold,
      surface: palette.darkSurface,
      darkIsTrueBlack: palette.isOledBlack,
      appBarElevation: 0.0,
      useMaterial3: true,
      fontFamily: fontFamily,
      textTheme: AppTypography.createTextTheme(surfaceTokens.onL0),
      subThemesData: _subThemesData(),
      visualDensity: VisualDensity.standard,
    );
    final onPrimary = surfaceTokens.onL4;

    return baseTheme.copyWith(
      cardColor: palette.darkCard,
      scaffoldBackgroundColor: palette.darkScaffold,
      dividerColor: const Color(0x1AF8FAFC),
      colorScheme: baseTheme.colorScheme.copyWith(
        onPrimary: onPrimary,
        onSurface: const Color(0xFFF8FAFC),
        onSurfaceVariant: const Color(0xFFA1A1AA),
      ),
      inputDecorationTheme: _buildInputDecorationTheme(
        surfaceTokens: surfaceTokens,
        primary: palette.darkScheme.primary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return onPrimary;
          }
          return const Color(0xFFD4D4D8);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.darkScheme.primary;
          }
          return const Color(0x30FFFFFF);
        }),
      ),
      extensions: [surfaceTokens],
    );
  }

  /// Shared FlexSubThemesData for Glassmorphism harmony (radii and elevations).
  static FlexSubThemesData _subThemesData() => const FlexSubThemesData(
        interactionEffects: true,
        tintedDisabledControls: true,
        useM2StyleDividerInM3: false,
        inputDecoratorIsFilled: true,
        inputDecoratorBorderType: FlexInputBorderType.outline,
        alignedDropdown: true,
        navigationBarOpacity: 0.85,
        navigationBarMutedUnselectedIcon: true,
        appBarScrolledUnderElevation: 0.0,
        bottomNavigationBarElevation: 0.0,
        navigationBarElevation: 0.0,
        bottomSheetRadius: 24.0,
        dialogRadius: 20.0,
        cardRadius: 16.0,
        defaultRadius: 12.0,
      );

  /// Builds custom ThemeData from custom HSL colors.
  static ThemeData _buildCustomTheme({
    required Color primary,
    required Color surface,
    required Color background,
    required Brightness brightness,
    String? fontFamily,
  }) {
    final isDark = brightness == Brightness.dark;
    final scheme = FlexSchemeColor.from(
      primary: primary,
      brightness: brightness,
    );
    final surfaceTokens = isDark
        ? NexaSurfaceTokens.dark(accent: primary, seedTint: primary)
        : NexaSurfaceTokens.light(accent: primary, seedTint: primary);

    final switchTheme = SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return Colors.white;
        }
        return Colors.white70;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return primary;
        }
        return isDark ? const Color(0x30FFFFFF) : const Color(0x30000000);
      }),
    );

    final customInputTheme = _buildInputDecorationTheme(
      surfaceTokens: surfaceTokens,
      primary: primary,
    );

    return isDark
        ? FlexThemeData.dark(
            colors: scheme,
            scaffoldBackground: background,
            surface: surface,
            appBarElevation: 0.0,
            useMaterial3: true,
            fontFamily: fontFamily,
            textTheme: AppTypography.createTextTheme(),
            subThemesData: _subThemesData(),
            visualDensity: VisualDensity.standard,
          ).copyWith(
            scaffoldBackgroundColor: background,
            cardColor: surface,
            inputDecorationTheme: customInputTheme,
            switchTheme: switchTheme,
            extensions: [surfaceTokens],
          )
        : FlexThemeData.light(
            colors: scheme,
            scaffoldBackground: background,
            surface: surface,
            appBarElevation: 0.0,
            useMaterial3: true,
            fontFamily: fontFamily,
            textTheme: AppTypography.createTextTheme(),
            subThemesData: _subThemesData(),
            visualDensity: VisualDensity.standard,
          ).copyWith(
            scaffoldBackgroundColor: background,
            cardColor: surface,
            inputDecorationTheme: customInputTheme,
            switchTheme: switchTheme,
            extensions: [surfaceTokens],
          );
  }

  static InputDecorationTheme _buildInputDecorationTheme({
    required NexaSurfaceTokens surfaceTokens,
    required Color primary,
  }) {
    final baseBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14.0),
      borderSide: BorderSide.none,
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: surfaceTokens.level2,
      border: baseBorder,
      enabledBorder: baseBorder,
      disabledBorder: baseBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.0),
        borderSide: BorderSide(color: primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.0),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.0),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14.0,
        vertical: 12.0,
      ),
    );
  }
}
