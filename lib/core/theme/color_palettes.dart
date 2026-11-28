import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'theme_preset.dart';

/// Immutable specification for a NEXA Theme Palette containing complete
/// dark and light color tokens and FlexColorScheme configurations.
@immutable
class NexaPalette {
  const NexaPalette({
    required this.preset,
    required this.name,
    required this.description,
    required this.darkScaffold,
    required this.darkSurface,
    required this.darkCard,
    required this.darkScheme,
    required this.lightScaffold,
    required this.lightSurface,
    required this.lightCard,
    required this.lightScheme,
    this.isOledBlack = false,
  });

  final ThemePreset preset;
  final String name;
  final String description;
  final bool isOledBlack;

  // Dark mode colors
  final Color darkScaffold;
  final Color darkSurface;
  final Color darkCard;
  final FlexSchemeColor darkScheme;

  // Light mode colors
  final Color lightScaffold;
  final Color lightSurface;
  final Color lightCard;
  final FlexSchemeColor lightScheme;

  /// Resolves scaffold background by brightness.
  Color scaffoldBackground(Brightness brightness) =>
      brightness == Brightness.dark ? darkScaffold : lightScaffold;

  /// Resolves surface color by brightness.
  Color surfaceColor(Brightness brightness) =>
      brightness == Brightness.dark ? darkSurface : lightSurface;

  /// Resolves card container color by brightness.
  Color cardColor(Brightness brightness) =>
      brightness == Brightness.dark ? darkCard : lightCard;

  /// Resolves primary accent by brightness.
  Color primaryColor(Brightness brightness) =>
      brightness == Brightness.dark ? darkScheme.primary : lightScheme.primary;

  /// Converts this palette to a paired [FlexSchemeData] object.
  FlexSchemeData toFlexSchemeData() => FlexSchemeData(
        name: name,
        description: description,
        light: lightScheme,
        dark: darkScheme,
      );
}

/// Authoritative definitions for all preset theme palettes in NEXA Player.
abstract final class AppColorPalettes {
  AppColorPalettes._();

  // 0. NEXA Emerald (Default — Unified with NEXA Frontend Outdoor-Readable Cyber Emerald)
  static const nexaEmerald = NexaPalette(
    preset: ThemePreset.nexaEmerald,
    name: 'NEXA Emerald',
    description:
        'Crisp outdoor-readable emerald green and high-contrast slate matching NEXA web.',
    isOledBlack: false,
    darkScaffold: Color(0xFF0B0D11), // NEXA workspace L0
    darkSurface: Color(0xFF13161C),  // NEXA workspace L1
    darkCard: Color(0xFF1B2028),     // NEXA workspace L2
    darkScheme: FlexSchemeColor(
      primary: Color(0xFF34D399),          // Mint Emerald (#34d399)
      primaryContainer: Color(0xFF073E29),
      secondary: Color(0xFF10B981),        // Cyber Emerald (#10b981)
      secondaryContainer: Color(0xFF064E3B),
      tertiary: Color(0xFF2DD4BF),         // Bright Teal
      tertiaryContainer: Color(0xFF134E4A),
      error: Color(0xFFF87171),
    ),
    lightScaffold: Color(0xFFF5F7F8), // NEXA daylight L0
    lightSurface: Color(0xFFEDF1F3),  // NEXA daylight L1/L2 well
    lightCard: Color(0xFFFFFFFF),     // Pure crisp white cards
    lightScheme: FlexSchemeColor(
      primary: Color(0xFF047857),          // Deep Emerald (#047857, >5.4:1 contrast)
      primaryContainer: Color(0xFFD1FAE5),
      secondary: Color(0xFF059669),        // Emerald (#059669)
      secondaryContainer: Color(0xFFE5F5ED),
      tertiary: Color(0xFF0D9488),         // Deep Teal
      tertiaryContainer: Color(0xFFCCFBF1),
      error: Color(0xFFB91C1C),
    ),
  );

  // 1. Midnight Black (AMOLED True Black)
  static const midnightBlack = NexaPalette(
    preset: ThemePreset.midnightBlack,
    name: 'Midnight Black',
    description: 'Pure AMOLED pitch black with electric cyan and neon lime accents.',
    isOledBlack: true,
    darkScaffold: Color(0xFF000000), // Pure AMOLED #000000
    darkSurface: Color(0xFF0D0D0D),  // Deep charcoal
    darkCard: Color(0xFF0D0D0D),
    darkScheme: FlexSchemeColor(
      primary: Color(0xFF00E5FF),          // Electric Cyan
      primaryContainer: Color(0xFF004D56),
      secondary: Color(0xFF76FF03),        // Neon Lime
      secondaryContainer: Color(0xFF235400),
      tertiary: Color(0xFFFF007F),         // Electric Rose
      tertiaryContainer: Color(0xFF5A002B),
      error: Color(0xFFFF5252),
    ),
    lightScaffold: Color(0xFFF5F5F7), // Apple neutral gray
    lightSurface: Color(0xFFFFFFFF),
    lightCard: Color(0xFFFFFFFF),
    lightScheme: FlexSchemeColor(
      primary: Color(0xFF00838F),          // Deep Cyan (contrast protected)
      primaryContainer: Color(0xFFB2EBF2),
      secondary: Color(0xFF33691E),        // Forest Lime
      secondaryContainer: Color(0xFFDCEDC8),
      tertiary: Color(0xFFAD1457),
      tertiaryContainer: Color(0xFFF8BBD0),
      error: Color(0xFFD32F2F),
    ),
  );

  // 2. Deep Space (Cosmic Navy & Indigo)
  static const deepSpace = NexaPalette(
    preset: ThemePreset.deepSpace,
    name: 'Deep Space',
    description: 'Cosmic navy void with celestial indigo and stellar cyan highlights.',
    isOledBlack: false,
    darkScaffold: Color(0xFF111625), // Smooth cosmic slate-navy
    darkSurface: Color(0xFF192238),  // Stellar surface
    darkCard: Color(0xFF212D48),
    darkScheme: FlexSchemeColor(
      primary: Color(0xFF6366F1),          // Indigo
      primaryContainer: Color(0xFF282A73),
      secondary: Color(0xFF00E5FF),        // Stellar Cyan
      secondaryContainer: Color(0xFF004D56),
      tertiary: Color(0xFF818CF8),         // Nebula Lilac
      tertiaryContainer: Color(0xFF3730A3),
      error: Color(0xFFFF5252),
    ),
    lightScaffold: Color(0xFFF0F4FA),
    lightSurface: Color(0xFFFFFFFF),
    lightCard: Color(0xFFFFFFFF),
    lightScheme: FlexSchemeColor(
      primary: Color(0xFF4338CA),          // Deep Indigo
      primaryContainer: Color(0xFFE0E7FF),
      secondary: Color(0xFF0284C7),        // Sky Azure
      secondaryContainer: Color(0xFFE0F2FE),
      tertiary: Color(0xFF6366F1),
      tertiaryContainer: Color(0xFFEEF2FF),
      error: Color(0xFFD32F2F),
    ),
  );

  // 3. Sakura (Cherry Blossom & Rose)
  static const sakura = NexaPalette(
    preset: ThemePreset.sakura,
    name: 'Sakura',
    description: 'Cherry blossom petals with rose pinks and night blossom plum.',
    isOledBlack: false,
    darkScaffold: Color(0xFF1F0B12), // Dark Plum
    darkSurface: Color(0xFF2D121C),  // Night Blossom
    darkCard: Color(0xFF3B1A27),
    darkScheme: FlexSchemeColor(
      primary: Color(0xFFE91E63),          // Sakura Rose
      primaryContainer: Color(0xFF5C102A),
      secondary: Color(0xFFFF80AB),        // Petal Pink
      secondaryContainer: Color(0xFF5E1332),
      tertiary: Color(0xFFFFD1DC),         // Blossom White-Pink
      tertiaryContainer: Color(0xFF4A1525),
      error: Color(0xFFFF5252),
    ),
    lightScaffold: Color(0xFFFFF5F7), // Pale Petal Light
    lightSurface: Color(0xFFFFE4E9),  // Blossom Surface
    lightCard: Color(0xFFFFFFFF),
    lightScheme: FlexSchemeColor(
      primary: Color(0xFFC2185B),          // Deep Blossom Rose
      primaryContainer: Color(0xFFF8BBD0),
      secondary: Color(0xFFE91E63),        // Sakura Accent
      secondaryContainer: Color(0xFFFFCDD2),
      tertiary: Color(0xFFAD1457),
      tertiaryContainer: Color(0xFFFCE4EC),
      error: Color(0xFFD32F2F),
    ),
  );

  // 3b. Girly Pink (Vibrant Bubblegum & Pastel Blush)
  static const girlyPink = NexaPalette(
    preset: ThemePreset.girlyPink,
    name: 'Girly Pink',
    description: 'Playful bubblegum pink and pastel blush with crisp outdoor readability.',
    isOledBlack: false,
    darkScaffold: Color(0xFF1A0B14), // Deep Berry Velvet
    darkSurface: Color(0xFF281220),  // Rich Plum Rose
    darkCard: Color(0xFF36192C),     // Velvet Pink Card
    darkScheme: FlexSchemeColor(
      primary: Color(0xFFFF66B2),          // Bright Bubblegum Pink
      primaryContainer: Color(0xFF6B1443),
      secondary: Color(0xFFFF99CC),        // Cotton Candy Pink
      secondaryContainer: Color(0xFF5A183B),
      tertiary: Color(0xFFF472B6),         // Flamingo Glow
      tertiaryContainer: Color(0xFF4C1333),
      error: Color(0xFFFF5252),
    ),
    lightScaffold: Color(0xFFFFF0F6), // Soft Blush Pink
    lightSurface: Color(0xFFFFE0EE),  // Pastel Rose Well
    lightCard: Color(0xFFFFFFFF),     // Crisp White Card
    lightScheme: FlexSchemeColor(
      primary: Color(0xFFDB2777),          // Vibrant Hot Pink
      primaryContainer: Color(0xFFFCE7F3),
      secondary: Color(0xFFEC4899),        // Bubblegum Pink
      secondaryContainer: Color(0xFFFBCFE8),
      tertiary: Color(0xFFF472B6),         // Soft Flamingo Pink
      tertiaryContainer: Color(0xFFFDF2F8),
      error: Color(0xFFBE123C),
    ),
  );

  // 4. Ocean Blue (Marine Abyss)
  static const oceanBlue = NexaPalette(
    preset: ThemePreset.oceanBlue,
    name: 'Ocean Blue',
    description: 'Abyssal navy marine depths with azure waves and aqua highlights.',
    isOledBlack: false,
    darkScaffold: Color(0xFF0B192C), // Abyssal Navy
    darkSurface: Color(0xFF1E3E62),  // Deep Trench
    darkCard: Color(0xFF254B75),
    darkScheme: FlexSchemeColor(
      primary: Color(0xFF00B4D8),          // Azure Waves
      primaryContainer: Color(0xFF00445E),
      secondary: Color(0xFF40C4FF),        // Aqua Ripple
      secondaryContainer: Color(0xFF004B6E),
      tertiary: Color(0xFF48CAE4),         // Seafoam
      tertiaryContainer: Color(0xFF005A7A),
      error: Color(0xFFFF5252),
    ),
    lightScaffold: Color(0xFFF0F9FF), // Ocean Mist
    lightSurface: Color(0xFFE0F2FE),  // Coastal Shallows
    lightCard: Color(0xFFFFFFFF),
    lightScheme: FlexSchemeColor(
      primary: Color(0xFF0284C7),          // Deep Sea Blue
      primaryContainer: Color(0xFFBAE6FD),
      secondary: Color(0xFF0EA5E9),        // Sky Marine
      secondaryContainer: Color(0xFFE0F2FE),
      tertiary: Color(0xFF0369A1),
      tertiaryContainer: Color(0xFFE0F2FE),
      error: Color(0xFFD32F2F),
    ),
  );

  // 5. Forest Green (Neon Canopy & Pine)
  static const forestGreen = NexaPalette(
    preset: ThemePreset.forestGreen,
    name: 'Forest Green',
    description: 'Deep canopy wilderness with glowing neon canopy and fresh mint.',
    isOledBlack: false,
    darkScaffold: Color(0xFF102016), // Smooth deep pine
    darkSurface: Color(0xFF183121),  // Pine Surface
    darkCard: Color(0xFF21422C),
    darkScheme: FlexSchemeColor(
      primary: Color(0xFF00E676),          // Neon Canopy
      primaryContainer: Color(0xFF004D25),
      secondary: Color(0xFF69F0AE),        // Mint Glow
      secondaryContainer: Color(0xFF005331),
      tertiary: Color(0xFFB9F6CA),         // Leaf Highlight
      tertiaryContainer: Color(0xFF005C36),
      error: Color(0xFFFF5252),
    ),
    lightScaffold: Color(0xFFF2FBF5), // Forest Dew
    lightSurface: Color(0xFFE8F5E9),
    lightCard: Color(0xFFFFFFFF),
    lightScheme: FlexSchemeColor(
      primary: Color(0xFF16A34A),          // Emerald Green
      primaryContainer: Color(0xFFDCFCE7),
      secondary: Color(0xFF2E7D32),        // Pine Forest
      secondaryContainer: Color(0xFFA5D6A7),
      tertiary: Color(0xFF15803D),
      tertiaryContainer: Color(0xFFDCFCE7),
      error: Color(0xFFD32F2F),
    ),
  );

  // 6. Lava (Volcanic Magma & Amber)
  static const lava = NexaPalette(
    preset: ThemePreset.lava,
    name: 'Lava',
    description: 'Smoldering volcanic rock with molten blaze and fiery amber.',
    isOledBlack: false,
    darkScaffold: Color(0xFF1C0E0C), // Smooth volcanic basalt
    darkSurface: Color(0xFF2D1612),  // Warm Magma Surface
    darkCard: Color(0xFF3E1F1A),
    darkScheme: FlexSchemeColor(
      primary: Color(0xFFFF3D00),          // Molten Blaze
      primaryContainer: Color(0xFF5C1400),
      secondary: Color(0xFFFF9100),        // Amber Flame
      secondaryContainer: Color(0xFF5E3500),
      tertiary: Color(0xFFFFAB40),         // Ember Glow
      tertiaryContainer: Color(0xFF663B00),
      error: Color(0xFFFF5252),
    ),
    lightScaffold: Color(0xFFFFF7F5), // Warm Ash White
    lightSurface: Color(0xFFFFEDE8),
    lightCard: Color(0xFFFFFFFF),
    lightScheme: FlexSchemeColor(
      primary: Color(0xFFEA580C),          // Deep Blaze
      primaryContainer: Color(0xFFFFEDD5),
      secondary: Color(0xFFD97706),        // Burnt Amber
      secondaryContainer: Color(0xFFFEF3C7),
      tertiary: Color(0xFFC2410C),
      tertiaryContainer: Color(0xFFFFE4E6),
      error: Color(0xFFD32F2F),
    ),
  );

  // 7. Daylight (Clean Architectural Daylight)
  static const daylight = NexaPalette(
    preset: ThemePreset.daylight,
    name: 'Daylight',
    description: 'Crisp architectural daylight with royal blue and calm teal.',
    isOledBlack: false,
    darkScaffold: Color(0xFF0F172A), // Slate Twilight
    darkSurface: Color(0xFF1E293B),  // Dark Slate Surface
    darkCard: Color(0xFF334155),
    darkScheme: FlexSchemeColor(
      primary: Color(0xFF60A5FA),          // Sky Blue
      primaryContainer: Color(0xFF1E3A8A),
      secondary: Color(0xFF14B8A6),        // Breeze Teal
      secondaryContainer: Color(0xFF134E4A),
      tertiary: Color(0xFF38BDF8),
      tertiaryContainer: Color(0xFF075985),
      error: Color(0xFFFF5252),
    ),
    lightScaffold: Color(0xFFF8FAFC), // Crisp Slate Daylight
    lightSurface: Color(0xFFFFFFFF),  // Pure White Surface
    lightCard: Color(0xFFFFFFFF),
    lightScheme: FlexSchemeColor(
      primary: Color(0xFF2563EB),          // Royal Blue
      primaryContainer: Color(0xFFDBEAFE),
      secondary: Color(0xFF0D9488),        // Dark Teal
      secondaryContainer: Color(0xFFCCFBF1),
      tertiary: Color(0xFF0284C7),
      tertiaryContainer: Color(0xFFE0F2FE),
      error: Color(0xFFD32F2F),
    ),
  );

  // 8. Neon Purple (Cyberpunk Obsidian & Violet)
  static const neonPurple = NexaPalette(
    preset: ThemePreset.neonPurple,
    name: 'Neon Purple',
    description: 'Cyberpunk obsidian night with electric fuchsia and neon violet.',
    isOledBlack: false,
    darkScaffold: Color(0xFF0F071A), // Cyber Obsidian
    darkSurface: Color(0xFF1D1133),  // Neon Void Surface
    darkCard: Color(0xFF2C194D),
    darkScheme: FlexSchemeColor(
      primary: Color(0xFFD946EF),          // Electric Fuchsia
      primaryContainer: Color(0xFF581163),
      secondary: Color(0xFFA855F7),        // Neon Violet
      secondaryContainer: Color(0xFF451368),
      tertiary: Color(0xFFC084FC),         // Amethyst Pulse
      tertiaryContainer: Color(0xFF581C87),
      error: Color(0xFFFF5252),
    ),
    lightScaffold: Color(0xFFFAF5FF), // Soft Lavender Light
    lightSurface: Color(0xFFF3E8FF),  // Lavender Surface
    lightCard: Color(0xFFFFFFFF),
    lightScheme: FlexSchemeColor(
      primary: Color(0xFF9333EA),          // Deep Purple
      primaryContainer: Color(0xFFF3E8FF),
      secondary: Color(0xFFA21CAF),        // Deep Fuchsia
      secondaryContainer: Color(0xFFFAE8FF),
      tertiary: Color(0xFF7E22CE),
      tertiaryContainer: Color(0xFFF3E8FF),
      error: Color(0xFFD32F2F),
    ),
  );

  /// Map of all 10 preset palettes.
  static const Map<ThemePreset, NexaPalette> presets = {
    ThemePreset.nexaEmerald: nexaEmerald,
    ThemePreset.midnightBlack: midnightBlack,
    ThemePreset.deepSpace: deepSpace,
    ThemePreset.sakura: sakura,
    ThemePreset.girlyPink: girlyPink,
    ThemePreset.oceanBlue: oceanBlue,
    ThemePreset.forestGreen: forestGreen,
    ThemePreset.lava: lava,
    ThemePreset.daylight: daylight,
    ThemePreset.neonPurple: neonPurple,
  };

  /// List of built-in presets (excluding custom).
  static const List<NexaPalette> all = [
    nexaEmerald,
    midnightBlack,
    deepSpace,
    sakura,
    girlyPink,
    oceanBlue,
    forestGreen,
    lava,
    daylight,
    neonPurple,
  ];

  /// Get palette by preset enum with fallback to NEXA Emerald.
  static NexaPalette getPalette(ThemePreset preset) {
    return presets[preset] ?? nexaEmerald;
  }
}
